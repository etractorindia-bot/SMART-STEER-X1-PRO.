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
  static bool validVector(double x, double y, double z) =>
      x.isFinite && y.isFinite && z.isFinite;
  static bool validReceiverBytes(List<int> bytes) =>
      bytes.length <= 65536 && bytes.every((b) => b >= 0 && b <= 255);
  static bool canSync(String? expected, String? current, bool enabled) =>
      enabled && expected != null && expected.isNotEmpty && expected == current;
  /// Reject stale or inaccurate fixes for diagnostic display only.
  static bool usableFix(double lat, double lon, double accuracy, Duration age) =>
      validPosition(lat, lon) && acceptableAccuracy(accuracy) && freshTelemetry(age);
  /// Reject nonfinite or out-of-range sensor readings.
  static bool boundedVector(double x, double y, double z, double limit) =>
      validVector(x, y, z) && limit.isFinite && limit > 0 &&
      x.abs() <= limit && y.abs() <= limit && z.abs() <= limit;
  static bool get physicalSteeringEnabled => false;
}
