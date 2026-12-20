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
  test('physical steering lockout', () {
    expect(FieldValidation.physicalSteeringEnabled, isFalse);
  });
}
