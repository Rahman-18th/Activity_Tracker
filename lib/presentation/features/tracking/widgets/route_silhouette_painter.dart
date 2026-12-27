import 'package:flutter/material.dart';
import '../../../../domain/entities/tracking_session.dart';
import '../../../../domain/services/tracking_metrics_service.dart';

class RouteSilhouettePainter extends CustomPainter {
  final List<RoutePoint> points;
  final Color strokeColor;
  final double strokeWidth;
  final bool showEndpoints;

  const RouteSilhouettePainter({
    required this.points,
    required this.strokeColor,
    this.strokeWidth = 4.5,
    this.showEndpoints = false,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final normalized = TrackingMetricsService.projectRouteToUnitBox(points);
    if (normalized.length < 2) {
      return;
    }

    final padding = strokeWidth * 2.2;
    final drawW = size.width - padding * 2;
    final drawH = size.height - padding * 2;
    if (drawW <= 0 || drawH <= 0) {
      return;
    }
    final side = drawW < drawH ? drawW : drawH;
    final offsetX = (size.width - side) / 2.0;
    final offsetY = (size.height - side) / 2.0;

    final path = Path();
    for (var i = 0; i < normalized.length; i++) {
      final px = offsetX + normalized[i].x * side;
      final py = offsetY + normalized[i].y * side;
      if (i == 0) {
        path.moveTo(px, py);
      } else {
        path.lineTo(px, py);
      }
    }

    final paint = Paint()
      ..color = strokeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    canvas.drawPath(path, paint);

    if (showEndpoints) {
      final first = Offset(
        offsetX + normalized.first.x * side,
        offsetY + normalized.first.y * side,
      );
      final last = Offset(
        offsetX + normalized.last.x * side,
        offsetY + normalized.last.y * side,
      );
      final dotRadius = strokeWidth * 1.15;
      canvas.drawCircle(
        first,
        dotRadius,
        Paint()..color = strokeColor.withValues(alpha: 0.7),
      );
      canvas.drawCircle(
        last,
        dotRadius,
        Paint()..color = strokeColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant RouteSilhouettePainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.strokeColor != strokeColor ||
        oldDelegate.strokeWidth != strokeWidth ||
        oldDelegate.showEndpoints != showEndpoints;
  }
}

/// Latar kotak-kotak halus hanya untuk pratinjau mode transparan (tidak ikut ter-export).
class CheckerboardPainter extends CustomPainter {
  final Color lightColor;
  final Color darkColor;
  final double cellSize;

  const CheckerboardPainter({
    this.lightColor = const Color(0xFF3A3A3A),
    this.darkColor = const Color(0xFF282828),
    this.cellSize = 14.0,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final lightPaint = Paint()..color = lightColor;
    final darkPaint = Paint()..color = darkColor;
    final cols = (size.width / cellSize).ceil();
    final rows = (size.height / cellSize).ceil();
    for (var r = 0; r < rows; r++) {
      for (var c = 0; c < cols; c++) {
        final rect = Rect.fromLTWH(
          c * cellSize,
          r * cellSize,
          cellSize,
          cellSize,
        );
        canvas.drawRect(rect, (r + c).isEven ? lightPaint : darkPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant CheckerboardPainter oldDelegate) =>
      oldDelegate.lightColor != lightColor ||
      oldDelegate.darkColor != darkColor ||
      oldDelegate.cellSize != cellSize;
}
