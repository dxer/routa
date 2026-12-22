import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../app/state/app_controller.dart';

/// Lightweight hand-painted traffic chart: no chart library, no WebView.
class TrafficSparkline extends StatelessWidget {
  const TrafficSparkline({
    super.key,
    required this.points,
    required this.downColor,
    required this.upColor,
    required this.gridColor,
    this.height = 96,
    this.maxPoints = 60,
  });

  final List<TrafficPoint> points;
  final Color downColor;
  final Color upColor;
  final Color gridColor;
  final double height;
  final int maxPoints;

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: SizedBox(
        height: height,
        width: double.infinity,
        child: CustomPaint(
          painter: _SparkPainter(
            points: points,
            downColor: downColor,
            upColor: upColor,
            gridColor: gridColor,
            maxPoints: maxPoints,
          ),
        ),
      ),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter({
    required this.points,
    required this.downColor,
    required this.upColor,
    required this.gridColor,
    required this.maxPoints,
  });

  final List<TrafficPoint> points;
  final Color downColor;
  final Color upColor;
  final Color gridColor;
  final int maxPoints;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    if (w <= 0 || h <= 0) return;

    // Baseline grid: three quiet horizontal guides.
    final gridPaint = Paint()
      ..color = gridColor.withValues(alpha: 0.55)
      ..strokeWidth = 1;
    for (final f in const [0.25, 0.55, 0.88]) {
      final y = h * f;
      canvas.drawLine(Offset(0, y), Offset(w, y), gridPaint);
    }

    final samples = points.length > maxPoints ? points.sublist(points.length - maxPoints) : points;
    if (samples.isEmpty) {
      // Idle flat line with a subtle pulse dot at the end.
      final y = h * 0.78;
      final idle = Paint()
        ..color = downColor.withValues(alpha: 0.35)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round;
      canvas.drawLine(Offset(0, y), Offset(w - 6, y), idle);
      canvas.drawCircle(Offset(w - 4, y), 3, Paint()..color = downColor.withValues(alpha: 0.45));
      return;
    }

    var maxValue = 1.0;
    for (final s in samples) {
      final d = s.down.toDouble();
      final u = s.up.toDouble();
      if (d > maxValue) maxValue = d;
      if (u > maxValue) maxValue = u;
    }
    // Headroom so the curve breathes.
    maxValue *= 1.18;
    final padTop = 8.0;
    final padBottom = 6.0;
    final chartH = h - padTop - padBottom;
    final step = samples.length > 1 ? w / (samples.length - 1) : 0.0;

    Offset pointAt(int i, double value) {
      final x = samples.length > 1 ? step * i : w;
      final norm = (value / maxValue).clamp(0.0, 1.0);
      return Offset(x, padTop + chartH * (1 - norm));
    }

    List<Offset> downs = <Offset>[];
    List<Offset> ups = <Offset>[];
    for (var i = 0; i < samples.length; i++) {
      downs.add(pointAt(i, samples[i].down.toDouble()));
      ups.add(pointAt(i, samples[i].up.toDouble()));
    }

    Path buildPath(List<Offset> pts) {
      final path = Path();
      if (pts.isEmpty) return path;
      path.moveTo(pts.first.dx, pts.first.dy);
      if (pts.length == 1) {
        path.lineTo(pts.first.dx, pts.first.dy);
        return path;
      }
      for (var i = 1; i < pts.length; i++) {
        final prev = pts[i - 1];
        final cur = pts[i];
        final mid = Offset((prev.dx + cur.dx) / 2, (prev.dy + cur.dy) / 2);
        path.quadraticBezierTo(prev.dx, prev.dy, mid.dx, mid.dy);
      }
      path.lineTo(pts.last.dx, pts.last.dy);
      return path;
    }

    final downPath = buildPath(downs);
    // Area fill under the download curve.
    final fillPath = Path.from(downPath)
      ..lineTo(downs.last.dx, h)
      ..lineTo(downs.first.dx, h)
      ..close();
    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [downColor.withValues(alpha: 0.22), downColor.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawPath(fillPath, fillPaint);

    final upPaint = Paint()
      ..color = upColor.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.7
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(buildPath(ups), upPaint);

    final downPaint = Paint()
      ..color = downColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(downPath, downPaint);

    // Leading dot with soft halo.
    final last = downs.last;
    canvas.drawCircle(last, 6, Paint()..color = downColor.withValues(alpha: 0.18));
    canvas.drawCircle(last, 3, Paint()..color = downColor);
  }

  @override
  bool shouldRepaint(covariant _SparkPainter oldDelegate) {
    if (!identical(oldDelegate.points, points)) return true;
    if (oldDelegate.downColor != downColor || oldDelegate.upColor != upColor) return true;
    return math.max(oldDelegate.points.length, 0) != math.max(points.length, 0);
  }
}
