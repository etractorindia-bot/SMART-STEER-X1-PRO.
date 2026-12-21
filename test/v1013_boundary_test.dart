import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/field_validation.dart';

void main() {
  for (final lat in [-90.001, -90.0, 0.0, 90.0, 90.001, double.nan]) {
    for (final lon in [-180.001, -180.0, 0.0, 180.0, 180.001, double.infinity]) {
      test('coordinate boundary $lat $lon', () {
        expect(FieldValidation.validPosition(lat, lon),
            lat >= -90 && lat <= 90 && lon >= -180 && lon <= 180);
      });
    }
  }
  for (final age in [-1, 0, 2999, 3000, 3001]) {
    test('telemetry age $age ms', () {
      expect(FieldValidation.freshTelemetry(Duration(milliseconds: age)),
          age >= 0 && age <= 3000);
    });
  }
  for (final accuracy in [-1.0, 0.0, 1.0, 2.0, 2.1, double.nan]) {
    for (final age in [-1, 0, 3000, 3001]) {
      test('diagnostic fix accuracy $accuracy age $age', () {
        expect(FieldValidation.usableFix(19, 75, accuracy, Duration(milliseconds: age)),
            accuracy >= 0 && accuracy <= 2 && age >= 0 && age <= 3000);
      });
    }
  }
  for (final x in [-21.0, -20.0, 0.0, 20.0, 21.0, double.infinity]) {
    for (final limit in [0.0, 10.0, 20.0, double.nan]) {
      test('bounded IMU $x limit $limit', () {
        expect(FieldValidation.boundedVector(x, 0, 0, limit),
            limit > 0 && x.abs() <= limit);
      });
    }
  }
  test('physical steering lockout', () {
    expect(FieldValidation.physicalSteeringEnabled, isFalse);
  });
}
