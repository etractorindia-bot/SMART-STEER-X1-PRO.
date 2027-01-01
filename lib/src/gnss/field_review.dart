import 'field_geometry.dart';
import 'mapping_validation.dart';

/// Immutable local sketch. Recompute the polygon only when a vertex changes,
/// never on a timer tick or an unrelated IMU update.
class FieldReview {
  FieldReview(Iterable<GeoPoint> vertices)
      : points = List<GeoPoint>.unmodifiable(
          vertices.map((p) => Map<String, double>.unmodifiable(p)),
        );

  final List<GeoPoint> points;
  late final String? error = boundaryError(points);
  late final double? squareMetres = error == null ? polygonArea(points) : null;
  double? get hectares => squareMetres == null ? null : squareMetres! / 10000;
  double? get acres => squareMetres == null ? null : squareMetres! / 4046.8564224;
  late final double? perimeter = error == null
      ? trackLength([...points, points.first])
      : null;

  String? captureIssue(GeoPoint? fix, Duration? age) {
    if (points.length >= 500) return 'Point limit reached';
    if (fix == null || age == null) return 'Waiting for phone GPS';
    final issue = gpsRejection(fix, fix['accuracy'] ?? double.nan, age);
    if (issue != null) return issue;
    if (points.any((p) => trackLength([p, fix]) < 0.1)) {
      return 'Duplicate points';
    }
    return null;
  }

  FieldReview undo() => points.isEmpty
      ? this
      : FieldReview(points.take(points.length - 1));

  FieldReview capture(GeoPoint fix, Duration age) =>
      captureIssue(fix, age) == null ? FieldReview([...points, fix]) : this;
}
