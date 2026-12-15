import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../planning/coverage_planner.dart';
import '../simulation/simulation_controller.dart';
import 'theme.dart';

/// Maps field metres onto the canvas, keeping the aspect ratio and rotating
/// the field 90° when that gives a bigger picture.
class FieldViewport {
  /// [overhang] extends the view beyond both field ends (metres) so headland
  /// turns that leave the field stay visible.
  FieldViewport(Size size, double fieldWidth, double fieldLength,
      {double padding = 14, double overhang = 0}) {
    final o = math.max(0.0, overhang);
    final viewL = fieldLength + 2 * o;
    final aw = math.max(1.0, size.width - 2 * padding);
    final ah = math.max(1.0, size.height - 2 * padding);
    final normal = math.min(aw / fieldWidth, ah / viewL);
    final turned = math.min(aw / viewL, ah / fieldWidth);
    rotated = turned > normal * 1.05;
    scale = rotated ? turned : normal;
    final drawW = (rotated ? viewL : fieldWidth) * scale;
    final drawH = (rotated ? fieldWidth : viewL) * scale;
    final ox = (size.width - drawW) / 2;
    final oy = (size.height - drawH) / 2;
    // Column-major 4x4 affine matrix.
    matrix = rotated
        ? Float64List.fromList(
            [0, scale, 0, 0, scale, 0, 0, 0, 0, 0, 1, 0, ox + o * scale, oy, 0, 1])
        : Float64List.fromList([
            scale, 0, 0, 0, 0, -scale, 0, 0, 0, 0, 1, 0, //
            ox, oy + (fieldLength + o) * scale, 0, 1,
          ]);
  }

  /// Viewport for a plan, including any turn overhang.
  factory FieldViewport.forPlan(Size size, CoveragePlan plan) => FieldViewport(
        size,
        plan.config.width,
        plan.config.length,
        overhang: plan.requiredHeadland - plan.config.headland,
      );

  late final bool rotated;
  late final double scale;
  late final Float64List matrix;

  /// Converts a size in logical pixels to metres.
  double px(double pixels) => pixels / scale;
}

ui.Path _polyline(List<Offset> pts) {
  final path = ui.Path();
  if (pts.isEmpty) return path;
  path.moveTo(pts.first.dx, pts.first.dy);
  for (var i = 1; i < pts.length; i++) {
    path.lineTo(pts[i].dx, pts[i].dy);
  }
  return path;
}

/// Static layer: field, headlands and planned guidance lines.
class FieldBasePainter extends CustomPainter {
  FieldBasePainter(this.plan);

  final CoveragePlan plan;

  @override
  void paint(Canvas canvas, Size size) {
    final c = plan.config;
    final vp = FieldViewport.forPlan(size, plan);
    canvas.save();
    canvas.transform(vp.matrix);

    final field = Rect.fromLTWH(0, 0, c.width, c.length);
    canvas.drawRect(field, Paint()..color = RtColors.headland);
    final inner = Rect.fromLTRB(
        c.headland, c.headland, c.width - c.headland, c.length - c.headland);
    canvas.drawRect(inner, Paint()..color = RtColors.crop);

    // Headland boundary (dashed feel via thin line).
    canvas.drawRect(
      inner,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = vp.px(1)
        ..color = Colors.white24,
    );
    canvas.drawRect(
      field,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = vp.px(2)
        ..color = Colors.white70,
    );

    // Planned path.
    canvas.drawPath(
      _polyline(plan.points),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = vp.px(1)
        ..color = Colors.white38,
    );

    // A / B markers of the first guidance line.
    final first = plan.passes.first;
    final r = vp.px(5);
    canvas.drawCircle(Offset(first.x, first.yFrom), r,
        Paint()..color = RtColors.blue);
    canvas.drawCircle(Offset(first.x, first.yTo), r,
        Paint()..color = RtColors.red);
    canvas.restore();
  }

  @override
  bool shouldRepaint(FieldBasePainter old) => old.plan != plan;
}

/// Dynamic layer: worked swaths, travelled path and the tractor.
class FieldProgressPainter extends CustomPainter {
  FieldProgressPainter(this.sim) : super(repaint: sim);

  final SimulationController sim;

  @override
  void paint(Canvas canvas, Size size) {
    final plan = sim.plan;
    if (plan == null) return;
    final c = plan.config;
    final vp = FieldViewport.forPlan(size, plan);
    final d = sim.distance;
    canvas.save();
    canvas.transform(vp.matrix);

    // Worked swaths.
    final swath = Paint()..color = RtColors.swath.withValues(alpha: 0.45);
    final half = c.implementWidth / 2;
    for (final p in plan.passes) {
      if (d <= p.startDistance) break;
      final done = math.min(d, p.endDistance) - p.startDistance;
      final dir = p.yTo > p.yFrom ? 1.0 : -1.0;
      final yEnd = p.yFrom + dir * done;
      canvas.drawRect(
        Rect.fromLTRB(p.x - half, math.min(p.yFrom, yEnd), p.x + half,
            math.max(p.yFrom, yEnd)),
        swath,
      );
    }

    // Current pass highlight (guidance line ahead of the tractor).
    if (sim.state != SimState.completed && sim.hasPlan) {
      final cur = plan.passes[plan.passIndexAt(d)];
      canvas.drawLine(
        Offset(cur.x, cur.yFrom),
        Offset(cur.x, cur.yTo),
        Paint()
          ..color = RtColors.amber.withValues(alpha: 0.9)
          ..strokeWidth = vp.px(1.6),
      );
    }

    _drawTractor(canvas, vp, plan.poseAt(d), c.implementWidth, sim.isWorking);
    canvas.restore();
  }

  void _drawTractor(Canvas canvas, FieldViewport vp, Pose pose,
      double implementWidth, bool working) {
    final f = Offset(math.cos(pose.heading), math.sin(pose.heading));
    final r = Offset(f.dy, -f.dx); // right-hand side vector
    final o = pose.position;
    Offset at(double fwd, double side) => o + f * fwd + r * side;

    // Body: at least 18 px long so it stays visible on big fields.
    final len = math.max(vp.px(18), 4.0);
    final wid = len * 0.62;

    // Implement bar behind the tractor, true to scale (min 2 px thick).
    final bar = Paint()
      ..color = working ? RtColors.swath : Colors.white54
      ..strokeWidth = math.max(vp.px(3), len * 0.12)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(at(-len * 0.55, -implementWidth / 2),
        at(-len * 0.55, implementWidth / 2), bar);

    final body = ui.Path()
      ..moveTo(at(len * 0.6, 0).dx, at(len * 0.6, 0).dy)
      ..lineTo(at(-len * 0.4, wid / 2).dx, at(-len * 0.4, wid / 2).dy)
      ..lineTo(at(-len * 0.25, 0).dx, at(-len * 0.25, 0).dy)
      ..lineTo(at(-len * 0.4, -wid / 2).dx, at(-len * 0.4, -wid / 2).dy)
      ..close();
    canvas.drawPath(body, Paint()..color = RtColors.amber);
    canvas.drawPath(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = vp.px(1.5)
        ..color = Colors.black87,
    );
  }

  @override
  bool shouldRepaint(FieldProgressPainter old) => old.sim != sim;
}
