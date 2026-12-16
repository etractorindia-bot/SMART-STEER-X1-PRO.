import 'dart:math' as math;
import 'dart:ui' show Offset;

import '../models/field_config.dart';

enum TurnType { none, uTurn, omega }

/// One straight guidance pass and where it sits along the full path.
class PassSpan {
  const PassSpan({
    required this.index,
    required this.x,
    required this.yFrom,
    required this.yTo,
    required this.startDistance,
    required this.endDistance,
  });

  final int index;
  final double x;
  final double yFrom;
  final double yTo;
  final double startDistance;
  final double endDistance;

  double get length => endDistance - startDistance;
}

/// Position and heading (radians, field frame, 0 = +x, π/2 = +y).
class Pose {
  const Pose(this.position, this.heading);
  final Offset position;
  final double heading;
}

/// A complete serpentine (boustrophedon) coverage plan with headland turns.
class CoveragePlan {
  CoveragePlan._({
    required this.config,
    required this.passes,
    required this.points,
    required this.cumulative,
    required this.spacing,
    required this.turnType,
    required this.turnDepth,
  });

  final FieldConfig config;
  final List<PassSpan> passes;

  /// Path polyline in metres, field frame.
  final List<Offset> points;

  /// Cumulative distance at each point of [points].
  final List<double> cumulative;

  /// Actual distance between pass centre lines (≤ nominal spacing so the
  /// last pass lands exactly on the inner headland line).
  final double spacing;

  final TurnType turnType;

  /// How far the turn path reaches beyond the headland line, in metres.
  final double turnDepth;

  int get passCount => passes.length;
  double get totalDistance => cumulative.last;
  double get passLength => passes.first.length;
  double get workDistance => passLength * passCount;
  double get turnDistance => totalDistance - workDistance;
  int get turnCount => passCount - 1;

  /// Effective overlap between neighbouring swaths after even distribution.
  double get effectiveOverlapPercent => passCount < 2
      ? 0
      : (1 - spacing / config.implementWidth).clamp(0.0, 1.0) * 100;

  /// Headland depth needed so tractor + implement stay inside the field
  /// while turning.
  double get requiredHeadland =>
      turnType == TurnType.none ? 0 : turnDepth + config.implementWidth / 2;

  bool get turnsFitHeadland => requiredHeadland <= config.headland + 1e-6;

  /// Area actually worked by the implement (overlaps counted once).
  double get coveredAreaM2 {
    final c = config;
    final across = passCount < 2
        ? c.implementWidth
        : spacing * (passCount - 1) + c.implementWidth;
    return across * passLength;
  }

  /// Distance along the path covered with the implement lowered,
  /// after travelling [distance] metres.
  double workDoneAt(double distance) {
    var sum = 0.0;
    for (final p in passes) {
      if (distance <= p.startDistance) break;
      sum += math.min(distance, p.endDistance) - p.startDistance;
    }
    return sum;
  }

  /// Index of the pass being worked, or the next pass when in a turn.
  int passIndexAt(double distance) {
    var lo = 0;
    var hi = passes.length - 1;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (distance < passes[mid].endDistance) {
        hi = mid;
      } else {
        lo = mid + 1;
      }
    }
    return lo;
  }

  bool isWorkingAt(double distance) {
    final p = passes[passIndexAt(distance)];
    return distance >= p.startDistance && distance <= p.endDistance;
  }

  Pose poseAt(double distance) {
    final d = distance.clamp(0.0, totalDistance);
    var lo = 0;
    var hi = cumulative.length - 1;
    while (hi - lo > 1) {
      final mid = (lo + hi) >> 1;
      if (cumulative[mid] <= d) {
        lo = mid;
      } else {
        hi = mid;
      }
    }
    final a = points[lo];
    final b = points[hi];
    final segLen = cumulative[hi] - cumulative[lo];
    final t = segLen <= 0 ? 0.0 : (d - cumulative[lo]) / segLen;
    final pos = Offset.lerp(a, b, t)!;
    final delta = b - a;
    return Pose(pos, math.atan2(delta.dy, delta.dx));
  }
}

class CoveragePlanner {
  const CoveragePlanner._();

  /// Builds a plan. The config must already be valid
  /// (see [FieldConfig.validate]).
  static CoveragePlan build(FieldConfig c) {
    final errors = c.validate();
    if (errors.isNotEmpty) {
      throw ArgumentError.value(errors, 'config', 'Invalid field configuration');
    }

    final n = c.estimatedPasses;
    final usable = c.width - 2 * c.headland - c.implementWidth;
    final spacing = n < 2 ? 0.0 : usable / (n - 1);
    final y0 = c.headland;
    final y1 = c.length - c.headland;
    final firstX = c.headland + c.implementWidth / 2;

    final points = <Offset>[];
    final cumulative = <double>[];
    final passes = <PassSpan>[];

    void add(Offset p) {
      if (points.isEmpty) {
        points.add(p);
        cumulative.add(0);
        return;
      }
      final step = (p - points.last).distance;
      if (step < 1e-9) return;
      points.add(p);
      cumulative.add(cumulative.last + step);
    }

    var turnType = TurnType.none;
    var turnDepth = 0.0;

    for (var k = 0; k < n; k++) {
      final x = firstX + k * spacing;
      final up = k.isEven;
      final from = up ? y0 : y1;
      final to = up ? y1 : y0;
      add(Offset(x, from));
      final start = cumulative.last;
      add(Offset(x, to));
      passes.add(PassSpan(
        index: k,
        x: x,
        yFrom: from,
        yTo: to,
        startDistance: start,
        endDistance: cumulative.last,
      ));

      if (k < n - 1) {
        final turn = _turn(x, x + spacing, to, up, c.minTurnRadius);
        turnType = turn.type;
        turnDepth = turn.depth;
        turn.points.forEach(add);
      }
    }

    return CoveragePlan._(
      config: c,
      passes: List.unmodifiable(passes),
      points: List.unmodifiable(points),
      cumulative: List.unmodifiable(cumulative),
      spacing: spacing,
      turnType: turnType,
      turnDepth: turnDepth,
    );
  }

  /// Turn from pass at [x1] to pass at [x2] (> x1) at headland line [yEdge].
  /// [atTop] is true when the turn happens at the far (y = length) end.
  /// Geometry is built for the top end and mirrored for the bottom end.
  static _Turn _turn(double x1, double x2, double yEdge, bool atTop, double r) {
    final d = x2 - x1;
    final sign = atTop ? 1.0 : -1.0;
    final local = <Offset>[];
    final TurnType type;
    final double depth;

    if (d / 2 >= r - 1e-9) {
      // Simple semicircular U-turn.
      local.addAll(_arc(Offset((x1 + x2) / 2, 0), d / 2, math.pi, -math.pi));
      type = TurnType.uTurn;
      depth = d / 2;
    } else {
      // Passes closer than the turning circle allows: bulb ("omega") turn.
      final c1 = Offset(x1 - r, 0);
      final c3 = Offset(x2 + r, 0);
      final half = (c3.dx - c1.dx) / 2;
      final h = math.sqrt(math.max(0, 4 * r * r - half * half));
      final c2 = Offset(c1.dx + half, h);
      final phi = math.atan2(h, half);
      local
        ..addAll(_arc(c1, r, 0, phi))
        ..addAll(_arc(c2, r, phi + math.pi, -(math.pi + 2 * phi)))
        ..addAll(_arc(c3, r, math.pi - phi, phi));
      type = TurnType.omega;
      depth = h + r;
    }

    return _Turn(
      local.map((p) => Offset(p.dx, yEdge + sign * p.dy)).toList(),
      type,
      depth,
    );
  }

  static List<Offset> _arc(Offset c, double r, double start, double sweep) {
    final steps = math.max(2, (sweep.abs() / (math.pi / 24)).ceil());
    return [
      for (var j = 1; j <= steps; j++)
        Offset(
          c.dx + r * math.cos(start + sweep * j / steps),
          c.dy + r * math.sin(start + sweep * j / steps),
        ),
    ];
  }
}

class _Turn {
  const _Turn(this.points, this.type, this.depth);
  final List<Offset> points;
  final TurnType type;
  final double depth;
}
