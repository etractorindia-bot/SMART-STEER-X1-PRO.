/// Field and implement parameters entered by the operator.
///
/// Coordinate convention used throughout the app:
/// * `x` runs across the field (0 .. [width]),
/// * `y` runs along the field (0 .. [length]); guidance passes are parallel
///   to the y axis.
library;

enum ConfigField { length, width, implementWidth, headland, overlap, turnRadius }

class FieldConfig {
  const FieldConfig({
    required this.length,
    required this.width,
    required this.implementWidth,
    required this.headland,
    required this.overlapPercent,
    required this.minTurnRadius,
  });

  static const FieldConfig defaults = FieldConfig(
    length: 100,
    width: 60,
    implementWidth: 1.8,
    headland: 10,
    overlapPercent: 5,
    minTurnRadius: 3.5,
  );

  /// Upper limit on generated passes to keep the planner and renderer fast.
  static const int maxPasses = 2000;

  static const double squareMetresPerAcre = 4046.8564224;
  static const double squareMetresPerHectare = 10000;

  final double length;
  final double width;
  final double implementWidth;
  final double headland;
  final double overlapPercent;
  final double minTurnRadius;

  /// Nominal distance between neighbouring pass centre lines.
  double get nominalSpacing => implementWidth * (1 - overlapPercent / 100);

  double get areaM2 => length * width;
  double get areaAcres => areaM2 / squareMetresPerAcre;
  double get areaHectares => areaM2 / squareMetresPerHectare;

  /// Validates every value and the relationships between them.
  /// Returns an empty map when the configuration is usable.
  Map<ConfigField, String> validate() {
    final errors = <ConfigField, String>{};

    String n(double v) =>
        v == v.roundToDouble() ? v.toInt().toString() : v.toString();

    void range(ConfigField f, double v, double min, double max, String unit,
        {bool minExclusive = false}) {
      if (!v.isFinite) {
        errors[f] = 'Enter a number';
      } else if (minExclusive ? v <= min : v < min) {
        errors[f] = minExclusive
            ? 'Must be > ${n(min)} $unit'
            : 'Must be ≥ ${n(min)} $unit';
      } else if (v > max) {
        errors[f] = 'Must be ≤ ${n(max)} $unit';
      }
    }

    range(ConfigField.length, length, 0, 5000, 'm', minExclusive: true);
    range(ConfigField.width, width, 0, 5000, 'm', minExclusive: true);
    range(ConfigField.implementWidth, implementWidth, 0.3, 30, 'm');
    range(ConfigField.headland, headland, 0, 100, 'm');
    range(ConfigField.overlap, overlapPercent, 0, 50, '%');
    range(ConfigField.turnRadius, minTurnRadius, 0, 30, 'm');
    if (errors.isNotEmpty) return errors;

    if (length - 2 * headland <= 0.5) {
      errors[ConfigField.headland] = 'Headlands leave no room along the length';
    } else if (width - 2 * headland < implementWidth) {
      errors[ConfigField.width] = 'Too narrow for implement + headlands';
    } else if (estimatedPasses > maxPasses) {
      errors[ConfigField.implementWidth] =
          'Over $maxPasses passes — use a wider implement';
    }
    return errors;
  }

  /// Pass count the planner will produce (valid only for a valid config).
  int get estimatedPasses {
    final usable = width - 2 * headland - implementWidth;
    if (usable <= 1e-9) return 1;
    return (usable / nominalSpacing - 1e-9).ceil() + 1;
  }

  FieldConfig copyWith({
    double? length,
    double? width,
    double? implementWidth,
    double? headland,
    double? overlapPercent,
    double? minTurnRadius,
  }) =>
      FieldConfig(
        length: length ?? this.length,
        width: width ?? this.width,
        implementWidth: implementWidth ?? this.implementWidth,
        headland: headland ?? this.headland,
        overlapPercent: overlapPercent ?? this.overlapPercent,
        minTurnRadius: minTurnRadius ?? this.minTurnRadius,
      );

  double valueOf(ConfigField f) => switch (f) {
        ConfigField.length => length,
        ConfigField.width => width,
        ConfigField.implementWidth => implementWidth,
        ConfigField.headland => headland,
        ConfigField.overlap => overlapPercent,
        ConfigField.turnRadius => minTurnRadius,
      };
}
