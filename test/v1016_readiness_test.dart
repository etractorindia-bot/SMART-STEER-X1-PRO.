import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/ultra_readiness.dart';
import 'package:steer/src/field_validation.dart';

void main() {
  final now = DateTime.utc(2026, 12, 24, 12);
  for (final ms in [-10000, -1, 0, 1, 999, 1000, 3000, 9999, 10000, 10001, 30000, 60000]) {
    test('receiver age $ms ms', () {
      final sample = now.subtract(Duration(milliseconds: ms));
      expect(receiverQuality(sample, now), ms < 0 ? SampleQuality.invalid :
          ms <= 10000 ? SampleQuality.recent : SampleQuality.stale);
    });
    test('disconnected receiver age $ms ms never appears live', () {
      expect(receiverQuality(now.subtract(Duration(milliseconds: ms)), now,
          connected: false), SampleQuality.offline);
    });
  }
  test('missing sample is offline', () => expect(receiverQuality(null, now), SampleQuality.offline));
  for (final field in [1.0, 100.0, 10000.0, 1000000.0]) {
    for (final ratio in [0.0, 0.1, 0.5, 0.9, 1.0, 1.5]) {
      for (final progress in [-1.0, 0.0, 0.3, 1.0, 2.0]) {
        test('coverage field $field ratio $ratio progress $progress', () {
          final plan = field * ratio;
          final work = plan * progress;
          final result = CoverageSnapshot(field, plan, work);
          final expectedPlan = plan.clamp(0.0, field);
          final expectedWork = work.clamp(0.0, expectedPlan);
          expect(result.planned, closeTo(expectedPlan, 0.000001));
          expect(result.worked, closeTo(expectedWork, 0.000001));
          expect(result.remaining + result.worked + result.outside, closeTo(field, 0.000001));
          expect(result.fieldPercent, closeTo(expectedWork / field * 100, 0.000001));
          expect(result.planPercent, closeTo(expectedPlan == 0 ? 0 : expectedWork / expectedPlan * 100, 0.000001));
          expect(FieldValidation.physicalSteeringEnabled, isFalse);
        });
      }
    }
  }
  for (final invalid in [double.nan, double.infinity, double.negativeInfinity, -1.0, 0.0]) {
    test('invalid field $invalid', () {
      final snapshot = CoverageSnapshot(invalid, 500, 200);
      expect(snapshot.fieldPercent, 0); expect(snapshot.remaining, 0);
    });
    test('invalid planned area $invalid', () {
      final snapshot = CoverageSnapshot(100, invalid, 25);
      expect(snapshot.planPercent, 0); expect(snapshot.outside, 100);
    });
  }
  for (final values in <List<double>>[[0,0,9.81], [9.81,0,0], [0,-9.81,0], [0,0,-9.81], [0,0,8], [0,0,12]]) {
    test('stationary gravity $values', () => expect(stationaryGravity(values[0],values[1],values[2]), isTrue));
  }
  for (final values in <List<double>>[[0,0,0], [0,0,7.99], [0,0,12.01], [20,0,0], [double.nan,0,0], [0,double.infinity,0]]) {
    test('gravity unsuitable $values', () => expect(stationaryGravity(values[0],values[1],values[2]), isFalse));
  }
  for (final v in [-36.0,-35.0,-1.0,0.0,1.0,35.0,36.0,double.nan,double.infinity]) {
    test('gyro bounds $v', () => expect(diagnosticGyro(v,0,0), v.isFinite && v.abs() <= 35));
  }
  for (final limit in [-1,0,1,25,100,101]) {
    for (final id in <int?>[null,-1,0,1,99999]) {
      test('inventory bounds $limit $id', () =>
        expect(validInventoryPage(limit,id), limit >= 1 && limit <= 100 && (id == null || id > 0)));
    }
  }
}
