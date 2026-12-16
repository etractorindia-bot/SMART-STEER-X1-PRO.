import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/field_config.dart';
import '../planning/coverage_planner.dart';

enum SimState { idle, ready, running, paused, completed }

/// Drives a virtual tractor along a [CoveragePlan].
///
/// Simulation only: nothing here talks to steering hardware.
class SimulationController extends ChangeNotifier {
  /// With [manualClock] no timer runs; call [advanceBy] to move the tractor
  /// (used to record smooth demo videos frame by frame).
  SimulationController({
    Duration tick = const Duration(milliseconds: 33),
    this.manualClock = false,
  }) : _tick = tick;

  final bool manualClock;

  static const double turnSpeedFactor = 0.6;
  static const double minSpeedKmh = 1;
  static const double maxSpeedKmh = 15;
  static const List<int> timeScales = [1, 5, 20, 60];

  final Duration _tick;
  Timer? _timer;
  final Stopwatch _clock = Stopwatch();

  CoveragePlan? _plan;
  SimState _state = SimState.idle;
  double _distance = 0;
  double _elapsedSeconds = 0;
  double _speedKmh = 4.5;
  int _timeScale = 5;

  CoveragePlan? get plan => _plan;
  SimState get state => _state;
  double get distance => _distance;
  double get elapsedSeconds => _elapsedSeconds;
  double get speedKmh => _speedKmh;
  int get timeScale => _timeScale;

  bool get isRunning => _state == SimState.running;
  bool get hasPlan => _plan != null;
  bool get canEditConfig => _state != SimState.running;

  double get progress {
    final p = _plan;
    if (p == null || p.totalDistance <= 0) return 0;
    return (_distance / p.totalDistance).clamp(0.0, 1.0);
  }

  double get workDone => _plan?.workDoneAt(_distance) ?? 0;

  /// Area worked so far, counting each pass at the effective swath spacing
  /// so overlaps are not double counted.
  double get workedAreaM2 {
    final p = _plan;
    if (p == null) return 0;
    final passFraction = p.passLength <= 0 ? 0.0 : workDone / p.passLength;
    if (p.passCount < 2) return passFraction * p.coveredAreaM2;
    final perPass = p.coveredAreaM2 / p.passCount;
    return passFraction * perPass;
  }

  bool get isWorking =>
      _plan != null && _state != SimState.idle && _plan!.isWorkingAt(_distance);

  int get currentPass => _plan == null ? 0 : _plan!.passIndexAt(_distance) + 1;

  double get currentSpeedKmh {
    if (_state != SimState.running) return 0;
    return isWorking ? _speedKmh : _speedKmh * turnSpeedFactor;
  }

  /// Time to finish the mission in real field time at the set speed.
  double get remainingSeconds {
    final p = _plan;
    if (p == null) return 0;
    final v = _speedKmh / 3.6;
    final remainingWork = (p.workDistance - workDone).clamp(0.0, p.workDistance);
    final remainingTurn =
        (p.totalDistance - _distance - remainingWork).clamp(0.0, double.infinity);
    return remainingWork / v + remainingTurn / (v * turnSpeedFactor);
  }

  double get totalMissionSeconds {
    final p = _plan;
    if (p == null) return 0;
    final v = _speedKmh / 3.6;
    return p.workDistance / v + p.turnDistance / (v * turnSpeedFactor);
  }

  /// Plans a new mission. Stops any running simulation.
  void load(FieldConfig config) {
    // Validate and build before changing the active mission.
    final nextPlan = CoveragePlanner.build(config);
    _stopTimer();
    _plan = nextPlan;
    _distance = 0;
    _elapsedSeconds = 0;
    _state = SimState.ready;
    notifyListeners();
  }

  void start() {
    if (_plan == null || _state == SimState.running) return;
    if (_state == SimState.completed) {
      _distance = 0;
      _elapsedSeconds = 0;
    }
    _state = SimState.running;
    _clock
      ..reset()
      ..start();
    if (!manualClock) _timer = Timer.periodic(_tick, (_) => _advance());
    notifyListeners();
  }

  void pause() {
    if (_state != SimState.running) return;
    _stopTimer();
    _state = SimState.paused;
    notifyListeners();
  }

  void reset() {
    _stopTimer();
    _distance = 0;
    _elapsedSeconds = 0;
    _state = _plan == null ? SimState.idle : SimState.ready;
    notifyListeners();
  }

  void setSpeed(double kmh) {
    if (!kmh.isFinite) return;
    _speedKmh = kmh.clamp(minSpeedKmh, maxSpeedKmh);
    notifyListeners();
  }

  void setTimeScale(int scale) {
    if (!timeScales.contains(scale)) return;
    _timeScale = scale;
    notifyListeners();
  }

  /// Advances the simulation by [realSeconds] of wall-clock time.
  /// Public for tests; normally called by the internal timer.
  @visibleForTesting
  void advanceBy(double realSeconds) {
    final p = _plan;
    if (p == null || _state != SimState.running ||
        !realSeconds.isFinite || realSeconds <= 0) return;
    var budget = realSeconds * _timeScale;
    if (!budget.isFinite) return;
    // Advance exactly to pass/turn boundaries at their respective speeds.
    // A large simulated time step never loops per frame or overshoots a pass.
    while (budget > 1e-9 && _distance < p.totalDistance) {
      final pass = p.passes[p.passIndexAt(_distance)];
      final working = _distance >= pass.startDistance;
      final boundary = working ? pass.endDistance : pass.startDistance;
      final v = (_speedKmh / 3.6) * (working ? 1 : turnSpeedFactor);
      final toBoundary = (boundary - _distance) / v;
      if (budget >= toBoundary) {
        _distance = boundary;
        _elapsedSeconds += toBoundary;
        budget -= toBoundary;
      } else {
        _distance = (_distance + v * budget).clamp(0.0, boundary);
        _elapsedSeconds += budget;
        budget = 0;
      }
    }
    if (_distance >= p.totalDistance) {
      _distance = p.totalDistance;
      _stopTimer();
      _state = SimState.completed;
    }
    notifyListeners();
  }

  void _advance() {
    final seconds = _clock.elapsedMicroseconds / 1e6;
    _clock
      ..reset()
      ..start();
    // Clamp long gaps (e.g. app was suspended) to avoid big jumps.
    advanceBy(seconds > 0.5 ? 0.5 : seconds);
  }

  void _stopTimer() {
    _timer?.cancel();
    _timer = null;
    _clock.stop();
  }

  @override
  void dispose() {
    _stopTimer();
    super.dispose();
  }
}
