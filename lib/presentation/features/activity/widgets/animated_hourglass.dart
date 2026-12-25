import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Animasi jam pasir bergaya kaca & dot-matrix yang ringan (tanpa package tambahan).
///
/// Menggunakan [ValueNotifier] + [CustomPainter] agar hanya kanvas yang digambar
/// ulang tanpa memicu rebuild widget dan tanpa mengunci `pumpAndSettle()` di test.
class AnimatedHourglass extends StatefulWidget {
  final double size;
  final Color color;
  final bool isRunning;
  final bool isPaused;
  final double? staticFill;

  const AnimatedHourglass({
    super.key,
    this.size = 48,
    required this.color,
    this.isRunning = false,
    this.isPaused = false,
    this.staticFill,
  });

  @override
  State<AnimatedHourglass> createState() => _AnimatedHourglassState();
}

class _AnimatedHourglassState extends State<AnimatedHourglass>
    with WidgetsBindingObserver {
  static const Duration _frameInterval = Duration(milliseconds: 20);
  static const double _cycleSeconds = 3.6;

  final ValueNotifier<double> _phase = ValueNotifier<double>(0.0);
  Timer? _timer;
  bool _appInForeground = true;
  bool _reduceMotion = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _phase.value = _defaultStaticPhase();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _syncTimer();
  }

  @override
  void didUpdateWidget(covariant AnimatedHourglass oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isRunning != widget.isRunning ||
        oldWidget.isPaused != widget.isPaused ||
        oldWidget.staticFill != widget.staticFill) {
      _syncTimer();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _appInForeground = state == AppLifecycleState.resumed;
    _syncTimer();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _timer?.cancel();
    _phase.dispose();
    super.dispose();
  }

  double _defaultStaticPhase() {
    if (widget.staticFill != null) {
      // Map progress [0..1] into flow phase [0..0.78]
      return widget.staticFill!.clamp(0.0, 1.0) * 0.78;
    }
    if (widget.isPaused) {
      return 0.36;
    }
    return 0.08;
  }

  void _syncTimer() {
    final shouldAnimate =
        widget.isRunning && _appInForeground && !_reduceMotion;
    if (shouldAnimate) {
      _timer ??= Timer.periodic(_frameInterval, (_) {
        const delta = 0.02 / _cycleSeconds;
        var next = _phase.value + delta;
        if (next >= 1.0) {
          next -= 1.0;
        }
        _phase.value = next;
      });
    } else {
      _timer?.cancel();
      _timer = null;
      _phase.value = _defaultStaticPhase();
    }
  }

  @override
  Widget build(BuildContext context) {
    final brightness = Theme.of(context).brightness;
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _HourglassPainter(
            phase: _phase,
            color: widget.color,
            isRunning: widget.isRunning && !_reduceMotion,
            isDark: brightness == Brightness.dark,
          ),
        ),
      ),
    );
  }
}

class _HourglassPainter extends CustomPainter {
  final ValueNotifier<double> phase;
  final Color color;
  final bool isRunning;
  final bool isDark;

  _HourglassPainter({
    required this.phase,
    required this.color,
    required this.isRunning,
    required this.isDark,
  }) : super(repaint: phase);

  @override
  void paint(Canvas canvas, Size size) {
    final t = phase.value.clamp(0.0, 1.0);
    const flowEnd = 0.78;

    final double drainProgress;
    final double rotation;
    final bool isFlipping;

    if (t <= flowEnd) {
      drainProgress = (t / flowEnd).clamp(0.0, 1.0);
      rotation = 0.0;
      isFlipping = false;
    } else {
      drainProgress = 1.0;
      final flipT = ((t - flowEnd) / (1.0 - flowEnd)).clamp(0.0, 1.0);
      rotation = Curves.easeInOutBack.transform(flipT) * math.pi;
      isFlipping = true;
    }

    final w = size.width;
    final h = size.height;
    final cx = w / 2;
    final cy = h / 2;

    canvas.save();
    canvas.translate(cx, cy);
    canvas.rotate(rotation);
    canvas.translate(-cx, -cy);

    final padX = w * 0.16;
    final capThickness = (h * 0.085).clamp(2.2, 5.5);
    final topY = h * 0.10 + capThickness;
    final bottomY = h * 0.90 - capThickness;
    final midY = (topY + bottomY) / 2;
    final neckHalfW = w * 0.065;
    final bulbLeft = padX;
    final bulbRight = w - padX;
    final bulbHalfH = (bottomY - topY) / 2;

    // Bentuk kaca atas & bawah yang halus
    final upperBulb = Path()
      ..moveTo(bulbLeft, topY)
      ..lineTo(bulbRight, topY)
      ..cubicTo(
        bulbRight,
        topY + bulbHalfH * 0.62,
        cx + neckHalfW * 1.8,
        midY - bulbHalfH * 0.24,
        cx + neckHalfW,
        midY,
      )
      ..lineTo(cx - neckHalfW, midY)
      ..cubicTo(
        cx - neckHalfW * 1.8,
        midY - bulbHalfH * 0.24,
        bulbLeft,
        topY + bulbHalfH * 0.62,
        bulbLeft,
        topY,
      )
      ..close();

    final lowerBulb = Path()
      ..moveTo(cx - neckHalfW, midY)
      ..lineTo(cx + neckHalfW, midY)
      ..cubicTo(
        cx + neckHalfW * 1.8,
        midY + bulbHalfH * 0.24,
        bulbRight,
        bottomY - bulbHalfH * 0.62,
        bulbRight,
        bottomY,
      )
      ..lineTo(bulbLeft, bottomY)
      ..cubicTo(
        bulbLeft,
        bottomY - bulbHalfH * 0.62,
        cx - neckHalfW * 1.8,
        midY + bulbHalfH * 0.24,
        cx - neckHalfW,
        midY,
      )
      ..close();

    // Isi kaca transparan lembut
    final glassFill = Paint()
      ..color = color.withValues(alpha: isDark ? 0.14 : 0.09)
      ..style = PaintingStyle.fill;
    canvas.drawPath(upperBulb, glassFill);
    canvas.drawPath(lowerBulb, glassFill);

    final sandPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final sandSoftPaint = Paint()
      ..color = color.withValues(alpha: 0.72)
      ..style = PaintingStyle.fill;

    // Pasir di ruang atas (semakin berkurang)
    final topLevelRatio = (1.0 - drainProgress).clamp(0.0, 1.0);
    if (topLevelRatio > 0.01) {
      canvas.save();
      canvas.clipPath(upperBulb);
      final sandTopY = midY - bulbHalfH * (0.86 * math.pow(topLevelRatio, 0.72));
      final funnelDip = math.min(h * 0.06, (midY - sandTopY) * 0.28);
      final topSandPath = Path()
        ..moveTo(bulbLeft - 2, sandTopY)
        ..quadraticBezierTo(cx, sandTopY + funnelDip, bulbRight + 2, sandTopY)
        ..lineTo(bulbRight + 2, midY + 1)
        ..lineTo(bulbLeft - 2, midY + 1)
        ..close();
      canvas.drawPath(topSandPath, sandPaint);
      canvas.restore();
    }

    // Pasir di ruang bawah (menggunung naik)
    final bottomLevelRatio = drainProgress.clamp(0.0, 1.0);
    if (bottomLevelRatio > 0.01) {
      canvas.save();
      canvas.clipPath(lowerBulb);
      final baseSandHeight =
          bulbHalfH * (0.84 * math.pow(bottomLevelRatio, 0.76));
      final moundY = bottomY - baseSandHeight;
      final sideRise = math.min(baseSandHeight * 0.52, bulbHalfH * 0.26);
      final bottomSandPath = Path()
        ..moveTo(bulbLeft - 2, bottomY + 2)
        ..lineTo(bulbLeft - 2, moundY + sideRise)
        ..quadraticBezierTo(
          cx,
          moundY - sideRise * 0.35,
          bulbRight + 2,
          moundY + sideRise,
        )
        ..lineTo(bulbRight + 2, bottomY + 2)
        ..close();
      canvas.drawPath(bottomSandPath, sandPaint);
      canvas.restore();
    }

    // Aliran butiran pasir dot-matrix saat tidak membalik
    if (!isFlipping && topLevelRatio > 0.04) {
      final streamTop = midY - h * 0.01;
      final streamBottom =
          (bottomY - bulbHalfH * (0.78 * math.pow(bottomLevelRatio, 0.76)))
              .clamp(midY + 1, bottomY);
      final streamLen = streamBottom - streamTop;
      if (streamLen > 2) {
        final dotRadius = (w * 0.028).clamp(0.9, 2.1);
        final grainCount = streamLen > 12 ? 6 : 4;
        final scrollOffset = isRunning ? (t * 24.0) % 1.0 : 0.35;

        for (var i = 0; i < grainCount; i++) {
          final frac = ((i + scrollOffset) / grainCount).clamp(0.0, 1.0);
          final gy = streamTop + frac * streamLen;
          final sway = isRunning
              ? math.sin((frac * 6 + t * 28) * math.pi) * (w * 0.016)
              : 0.0;
          canvas.drawCircle(
            Offset(cx + sway, gy),
            dotRadius * (i.isEven ? 1.0 : 0.78),
            i.isEven ? sandPaint : sandSoftPaint,
          );
        }

        // Percikan kecil di puncak gundukan bawah saat berjalan
        if (isRunning) {
          final splashR = dotRadius * 0.65;
          final splashY = streamBottom - h * 0.022 * math.sin(t * 42).abs();
          canvas.drawCircle(
            Offset(cx - w * 0.048, splashY),
            splashR,
            sandSoftPaint,
          );
          canvas.drawCircle(
            Offset(cx + w * 0.052, splashY + h * 0.01),
            splashR,
            sandSoftPaint,
          );
        }
      }
    }

    // Garis tepi kaca presisi
    final glassStroke = Paint()
      ..color = color.withValues(alpha: isDark ? 0.92 : 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.048).clamp(1.2, 2.4)
      ..strokeJoin = StrokeJoin.round
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(upperBulb, glassStroke);
    canvas.drawPath(lowerBulb, glassStroke);

    // Kilau kaca tipis di sisi kiri
    final glintPaint = Paint()
      ..color = Colors.white.withValues(alpha: isDark ? 0.32 : 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = (w * 0.024).clamp(0.8, 1.5)
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(
      Offset(bulbLeft + w * 0.09, topY + bulbHalfH * 0.22),
      Offset(cx - neckHalfW - w * 0.11, midY - bulbHalfH * 0.34),
      glintPaint,
    );

    // Tutup kapsul atas & bawah
    final capPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;
    final capLeft = padX - w * 0.055;
    final capWidth = w - capLeft * 2;
    final capRadius = Radius.circular(capThickness);

    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(capLeft, topY - capThickness, capWidth, capThickness),
        capRadius,
      ),
      capPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(capLeft, bottomY, capWidth, capThickness),
        capRadius,
      ),
      capPaint,
    );

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _HourglassPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.isRunning != isRunning ||
      oldDelegate.isDark != isDark ||
      oldDelegate.phase != phase;
}
