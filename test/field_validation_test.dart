import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/field_validation.dart';

void main() {
  test('coordinate boundaries', () {
    expect(FieldValidation.validPosition(90, -180), isTrue);
    expect(FieldValidation.validPosition(90.01, 0), isFalse);
    expect(FieldValidation.validPosition(double.nan, 0), isFalse);
  });
  test('accuracy boundaries', () {
    expect(FieldValidation.acceptableAccuracy(2), isTrue);
    expect(FieldValidation.acceptableAccuracy(2.01), isFalse);
    expect(FieldValidation.acceptableAccuracy(-1), isFalse);
    expect(FieldValidation.acceptableAccuracy(double.infinity), isFalse);
  });
  test('stale and future telemetry', () {
    expect(FieldValidation.freshTelemetry(const Duration(seconds: 3)), isTrue);
    expect(FieldValidation.freshTelemetry(const Duration(seconds: 4)), isFalse);
    expect(FieldValidation.freshTelemetry(const Duration(seconds: -1)), isFalse);
  });
  test('actuation stays disabled', () {
    expect(FieldValidation.physicalSteeringEnabled, isFalse);
  });
  for (final worked in [0.0, 1.0, 25.0, 50.0, 99.0, 100.0, 101.0, -1.0]) {
    for (final total in [0.0, 50.0, 100.0]) {
      test('coverage worked=$worked total=$total', () {
        final expected = total <= 0 || worked < 0 ? 0.0 : (worked >= total ? 100.0 : worked / total * 100);
        expect(FieldValidation.coveragePercent(worked, total), closeTo(expected, 0.000001));
      });
    }
  }
}
