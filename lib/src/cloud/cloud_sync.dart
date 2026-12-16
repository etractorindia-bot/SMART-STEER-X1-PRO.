import 'dart:async';

import '../app_info.dart';
import '../planning/coverage_planner.dart';
import '../simulation/simulation_controller.dart';
import 'cloud_service.dart';

/// Mirrors the simulation to the cloud: live telemetry for the fleet view
/// and one job record per run. Everything is best effort.
class CloudSync {
  CloudSync({
    required this.sim,
    required this.fieldName,
    required this.report,
    CloudService? service,
  }) : _cloud = service ?? cloud {
    sim.addListener(_onSim);
    _heartbeat = Timer.periodic(const Duration(seconds: 15), (_) => _push());
  }

  final SimulationController sim;
  final String Function() fieldName;
  final String Function() report;
  final CloudService _cloud;

  static const Duration liveInterval = Duration(seconds: 5);

  Timer? _heartbeat;
  SimState _prev = SimState.idle;
  CoveragePlan? _plan;
  String? _jobId;
  bool _creatingJob = false;
  DateTime _lastPush = DateTime.fromMillisecondsSinceEpoch(0);

  void _onSim() {
    final state = sim.state;
    if (!identical(sim.plan, _plan)) {
      _plan = sim.plan;
      _jobId = null; // a new plan is a new job
    }
    if (state != _prev) {
      final fresh = state == SimState.running &&
          (_prev == SimState.ready || _prev == SimState.completed || _prev == SimState.idle);
      if (fresh) _jobId = null;
      _prev = state;
      _push();
    } else if (state == SimState.running &&
        DateTime.now().difference(_lastPush) >= liveInterval) {
      _push();
    }
  }

  void _push() {
    if (!_cloud.canSync) return;
    _lastPush = DateTime.now();
    final plan = sim.plan;
    final now = DateTime.now();
    final pose = plan?.poseAt(sim.distance);

    unawaited(_cloud.pushTelemetry({
      'lastSeen': now,
      'appVersion': appVersion,
      'dataMode': 'simulation',
      'state': sim.state.name,
      'progress': sim.progress,
      'pass': sim.currentPass,
      'passCount': plan?.passCount ?? 0,
      'speedKmh': sim.currentSpeedKmh,
      'working': sim.isRunning && sim.isWorking,
      'x': pose?.position.dx ?? 0.0,
      'y': pose?.position.dy ?? 0.0,
      'heading': pose?.heading ?? 0.0,
      'fieldName': fieldName(),
      'field': plan == null ? null : CloudService.fieldMap(plan.config),
      'jobId': _jobId,
    }));

    final active = sim.state == SimState.running ||
        sim.state == SimState.paused ||
        sim.state == SimState.completed;
    if (plan == null || !active) return;

    final jobId = _jobId;
    if (jobId == null) {
      if (sim.state == SimState.running) unawaited(_createJob(plan));
      return;
    }
    final done = sim.state == SimState.completed;
    unawaited(_cloud.updateJob(jobId, {
      'dataMode': 'simulation',
      'state': sim.state.name,
      'progress': sim.progress,
      'distance': sim.distance,
      'workedAreaM2': sim.workedAreaM2,
      'speedKmh': sim.speedKmh,
      'updatedAt': now,
      if (sim.state != SimState.running) 'report': report(),
      if (done) 'endedAt': now,
    }));
  }

  Future<void> _createJob(CoveragePlan plan) async {
    if (_creatingJob) return;
    _creatingJob = true;
    try {
      final now = DateTime.now();
      final id = await _cloud.createJob({
        'dataMode': 'simulation',
        'fieldName': fieldName(),
        'field': CloudService.fieldMap(plan.config),
        'passCount': plan.passCount,
        'totalDistance': plan.totalDistance,
        'state': sim.state.name,
        'progress': sim.progress,
        'distance': sim.distance,
        'workedAreaM2': sim.workedAreaM2,
        'speedKmh': sim.speedKmh,
        'startedAt': now,
        'updatedAt': now,
        'endedAt': null,
        'report': '',
      });
      // Ignore the result if the plan changed while the request was in flight.
      if (id != null && identical(plan, sim.plan)) _jobId = id;
    } finally {
      _creatingJob = false;
    }
  }

  void dispose() {
    _heartbeat?.cancel();
    sim.removeListener(_onSim);
  }
}
