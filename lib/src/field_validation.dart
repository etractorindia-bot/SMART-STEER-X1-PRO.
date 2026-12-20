/// Read-only field validation. Never authorizes actuator output.
class FieldValidation {
  static bool validPosition(double lat, double lon) =>
      lat.isFinite && lon.isFinite && lat.abs() <= 90 && lon.abs() <= 180;
  static bool acceptableAccuracy(double metres, {double limit = 2}) =>
      metres.isFinite && limit.isFinite && metres >= 0 && limit > 0 && metres <= limit;
  static double coveragePercent(double worked, double total) {
    if (!worked.isFinite || !total.isFinite || total <= 0 || worked < 0) return 0;
    return (100 * worked / total).clamp(0.0, 100.0).toDouble();
  }
  static bool freshTelemetry(Duration age, {Duration limit = const Duration(seconds: 3)}) =>
      !age.isNegative && !limit.isNegative && age <= limit;
  static bool get physicalSteeringEnabled => false;
}
