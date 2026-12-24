import 'dart:math' as math;
import 'field_validation.dart';
import 'gnss/precision_diagnostics.dart';

/// Display classifications, never permissions or actuator commands.
enum SampleQuality { offline, stale, invalid, recent }

SampleQuality receiverQuality(DateTime? received, DateTime now,
    {bool connected = true}) {
  if (!connected || received == null) return SampleQuality.offline;
  final age = now.difference(received);
  if (age.isNegative) return SampleQuality.invalid;
  return FieldValidation.freshTelemetry(age, limit: const Duration(seconds: 10))
      ? SampleQuality.recent : SampleQuality.stale;
}

/// Only sensor magnitudes suitable for stationary tilt estimation.
bool stationaryGravity(double x, double y, double z) => tilt(x, y, z) != null;

bool diagnosticGyro(double x, double y, double z) =>
    FieldValidation.boundedVector(x, y, z, 35);

/// UI-only coverage snapshot. Clamp worked area to physically possible
/// simulated swaths, never interpret this as a measured field result.
class CoverageSnapshot {
  CoverageSnapshot(double field, double planned, double worked)
      : field = _nonnegative(field),
        planned = math.min(_nonnegative(field), _nonnegative(planned)),
        worked = math.min(math.min(_nonnegative(field), _nonnegative(planned)),
            _nonnegative(worked));
  final double field, planned, worked;
  static double _nonnegative(double v) => v.isFinite && v > 0 ? v : 0;
  double get remaining => planned - worked;
  double get outside => field - planned;
  double get fieldPercent => FieldValidation.coveragePercent(worked, field);
  double get planPercent => FieldValidation.coveragePercent(worked, planned);
}

/// Pagination input bounds for local field inventory. No migration needed.
bool validInventoryPage(int limit, int? beforeId) =>
    limit >= 1 && limit <= 100 && (beforeId == null || beforeId > 0);
