import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/models/field_config.dart';
import 'package:steer/src/planning/coverage_planner.dart';
import 'package:steer/src/simulation/simulation_controller.dart';

void main() {
  group('V10 runtime guards', () {
    test('planner rejects invalid configuration at runtime', () {
      expect(() => CoveragePlanner.build(FieldConfig.defaults.copyWith(length: double.nan)), throwsArgumentError);
    });
    test('simulation rejects invalid numeric inputs', () {
      final sim = SimulationController(manualClock: true)..load(FieldConfig.defaults);
      expect(() => sim.setSpeed(double.nan), throwsArgumentError);
      expect(() => sim.setTimeScale(0), throwsArgumentError);
      expect(() => sim.advanceBy(double.infinity), throwsArgumentError);
      expect(() => sim.advanceBy(-1), throwsArgumentError);
      sim.dispose();
    });
  });
  group('FieldConfig.validate', () {
    test('defaults are valid', () {
      expect(FieldConfig.defaults.validate(), isEmpty);
    });

    test('rejects non-numbers and out-of-range values', () {
      final c = FieldConfig.defaults.copyWith(length: double.nan, overlapPercent: 80);
      final e = c.validate();
      expect(e.keys, containsAll([ConfigField.length, ConfigField.overlap]));
    });

    test('rejects field too narrow for implement and headlands', () {
      final c = FieldConfig.defaults.copyWith(width: 10, headland: 5);
      expect(c.validate(), contains(ConfigField.width));
    });

    test('rejects headlands that consume the whole length', () {
      final c = FieldConfig.defaults.copyWith(length: 10, headland: 5);
      expect(c.validate(), contains(ConfigField.headland));
    });

    test('caps pass count', () {
      final c = FieldConfig.defaults.copyWith(width: 5000, implementWidth: 0.5);
      expect(c.validate(), contains(ConfigField.implementWidth));
    });
  });

  group('CoveragePlanner', () {
    test('passes cover the inner width edge to edge', () {
      const c = FieldConfig.defaults;
      final plan = CoveragePlanner.build(c);
      expect(plan.passes.first.x, closeTo(c.headland + c.implementWidth / 2, 1e-9));
      expect(plan.passes.last.x,
          closeTo(c.width - c.headland - c.implementWidth / 2, 1e-9));
      expect(plan.spacing, lessThanOrEqualTo(c.nominalSpacing + 1e-9));
      expect(plan.passLength, closeTo(c.length - 2 * c.headland, 1e-9));
    });

    test('path is continuous (no jumps between points)', () {
      for (final c in [
        FieldConfig.defaults,
        FieldConfig.defaults.copyWith(implementWidth: 6, minTurnRadius: 2),
        FieldConfig.defaults.copyWith(headland: 0, minTurnRadius: 0),
      ]) {
        final plan = CoveragePlanner.build(c);
        final maxStep = math.max(plan.passLength,
            2 * math.pi * math.max(c.minTurnRadius, plan.spacing) / 48 + 1e-6);
        for (var i = 1; i < plan.points.length; i++) {
          final step = (plan.points[i] - plan.points[i - 1]).distance;
          expect(step, lessThanOrEqualTo(maxStep + 1e-6));
        }
      }
    });

    test('uses U-turns when spacing allows, omega otherwise', () {
      final wide = CoveragePlanner.build(
          FieldConfig.defaults.copyWith(implementWidth: 8, minTurnRadius: 3));
      expect(wide.turnType, TurnType.uTurn);
      expect(wide.turnDepth, closeTo(wide.spacing / 2, 1e-9));

      final narrow = CoveragePlanner.build(FieldConfig.defaults);
      expect(narrow.turnType, TurnType.omega);
      expect(narrow.turnDepth, greaterThan(FieldConfig.defaults.minTurnRadius));
    });

    test('turn ends exactly on the next pass', () {
      final plan = CoveragePlanner.build(FieldConfig.defaults);
      for (var k = 0; k < plan.passCount - 1; k++) {
        final endOfTurn = plan.poseAt(plan.passes[k + 1].startDistance);
        expect(endOfTurn.position.dx, closeTo(plan.passes[k + 1].x, 1e-6));
        expect(endOfTurn.position.dy, closeTo(plan.passes[k + 1].yFrom, 1e-6));
      }
    });

    test('single pass field has no turns', () {
      final plan = CoveragePlanner.build(FieldConfig.defaults
          .copyWith(width: 1.8 + 12, implementWidth: 1.8, headland: 6));
      expect(plan.passCount, 1);
      expect(plan.turnType, TurnType.none);
      expect(plan.turnsFitHeadland, isTrue);
    });

    test('work distance and pose sampling', () {
      final plan = CoveragePlanner.build(FieldConfig.defaults);
      expect(plan.workDoneAt(plan.totalDistance), closeTo(plan.workDistance, 1e-6));
      expect(plan.workDoneAt(0), 0);
      final mid = plan.poseAt(plan.passes.first.length / 2);
      expect(mid.heading, closeTo(math.pi / 2, 1e-9));
      expect(plan.isWorkingAt(1), isTrue);
    });
  });

  group('SimulationController', () {
    test('runs to completion and reports full coverage', () {
      final sim = SimulationController()..load(FieldConfig.defaults);
      sim.setTimeScale(60);
      for (var i = 0; i < 100000 && sim.state != SimState.completed; i++) {
        sim.advanceBy(0.5);
      }
      expect(sim.state, SimState.completed);
      expect(sim.progress, 1.0);
      expect(sim.workedAreaM2, closeTo(sim.plan!.coveredAreaM2, 1e-3));
      expect(sim.elapsedSeconds,
          closeTo(sim.totalMissionSeconds, sim.totalMissionSeconds * 0.01));
      sim.dispose();
    });

    test('reset returns to ready', () {
      final sim = SimulationController()..load(FieldConfig.defaults);
      sim.advanceBy(10);
      sim.reset();
      expect(sim.state, SimState.ready);
      expect(sim.distance, 0);
      sim.dispose();
    });
  });
}
