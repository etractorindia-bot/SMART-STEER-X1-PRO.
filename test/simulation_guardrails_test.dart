import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/models/field_config.dart';
import 'package:steer/src/planning/coverage_planner.dart';
import 'package:steer/src/simulation/simulation_controller.dart';

void main() {
  late SimulationController sim;
  setUp(() {
    sim = SimulationController(manualClock: true)..load(FieldConfig.defaults);
  });
  tearDown(() => sim.dispose());

  test('ready and paused simulations do not advance', () {
    sim.advanceBy(20);
    expect(sim.distance, 0);
    sim.start();
    sim.advanceBy(1);
    sim.pause();
    final stopped = sim.distance;
    sim.advanceBy(20);
    expect(sim.distance, stopped);
    sim.start();
    sim.advanceBy(1);
    expect(sim.distance, greaterThan(stopped));
  });

  test('ignores invalid simulation inputs', () {
    sim.start();
    sim.setSpeed(double.nan);
    sim.setSpeed(double.infinity);
    sim.setTimeScale(0);
    sim.setTimeScale(999999);
    sim.advanceBy(double.infinity);
    sim.advanceBy(double.nan);
    sim.advanceBy(-1);
    expect(sim.speedKmh, 4.5);
    expect(sim.timeScale, 5);
    expect(sim.distance, 0);
    expect(sim.state, SimState.running);
  });

  test('invalid plan is rejected without discarding the current mission', () {
    final valid = sim.plan;
    sim.start();
    final invalid = FieldConfig.defaults.copyWith(length: 0);
    expect(() => CoveragePlanner.build(invalid), throwsArgumentError);
    expect(() => sim.load(invalid), throwsArgumentError);
    expect(identical(sim.plan, valid), isTrue);
    expect(sim.isRunning, isTrue);
  });

  test('large steps integrate exact field time and stop at the end', () {
    sim.setTimeScale(60);
    sim.start();
    sim.advanceBy(1000000);
    expect(sim.state, SimState.completed);
    expect(sim.distance, sim.plan!.totalDistance);
    expect(sim.elapsedSeconds, closeTo(sim.totalMissionSeconds, 1e-6));
    expect(sim.remainingSeconds, closeTo(0, 1e-6));
    final elapsed = sim.elapsedSeconds;
    sim.advanceBy(100);
    expect(sim.elapsedSeconds, elapsed);
  });

  test('pass lookup uses the next pass when turning', () {
    final plan = sim.plan!;
    for (var i = 0; i < plan.passCount - 1; i++) {
      final p = plan.passes[i];
      expect(plan.passIndexAt((p.startDistance + p.endDistance) / 2), i);
      expect(plan.passIndexAt(p.endDistance), i + 1);
      expect(plan.isWorkingAt(p.endDistance), isFalse);
    }
  });
}
