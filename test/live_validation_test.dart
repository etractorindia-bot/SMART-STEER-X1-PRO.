import 'package:flutter_test/flutter_test.dart';
import 'package:steer/src/field_validation.dart';

void main() {
  for (final lat in [-91.0, -90.0, 0.0, 90.0, 91.0]) {
    for (final lon in [-181.0, -180.0, 180.0, 181.0]) {
      test('position bounds $lat $lon', () {
        expect(FieldValidation.validPosition(lat, lon), lat.abs() <= 90 && lon.abs() <= 180);
      });
    }
  }
  test('future telemetry rejected', () {
    expect(FieldValidation.freshTelemetry(const Duration(milliseconds: -1)), isFalse);
  });
  test('invalid accuracy limit rejected', () {
    expect(FieldValidation.acceptableAccuracy(1, limit: double.nan), isFalse);
  });
}
