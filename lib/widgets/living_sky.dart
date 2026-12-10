import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/atmospheric_theme.dart';

/// Subtle 60fps living atmospheric backdrop that reacts to real weather & time of day.
class LivingSky extends StatefulWidget {
  const LivingSky({
    super.key,
    required this.palette,
    required this.weatherCode,
  });

  final AtmosphericPalette palette;
  final int weatherCode;

  @override
  State<LivingSky> createState() => _LivingSkyState();
}

class _LivingSkyState extends State<LivingSky> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 14),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  bool get _isRain =>
      (widget.weatherCode >= 51 && widget.weatherCode <= 67) ||
      (widget.weatherCode >= 80 && widget.weatherCode <= 99);

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          return CustomPaint(
            painter: _LivingSkyPainter(
              progress: _controller.value,
              palette: widget.palette,
              isRain: _isRain,
            ),
            size: Size.infinite,
          );
        },
      ),
    );
  }
}

class _LivingSkyPainter extends CustomPainter {
  _LivingSkyPainter({
    required this.progress,
    required this.palette,
    required this.isRain,
  });

  final double progress;
  final AtmosphericPalette palette;
  final bool isRain;

  @override
  void paint(Canvas canvas, Size size) {
    final angle = progress * math.pi * 2;

    // 1. Slow breathing horizon light curtain (editorial, never neon)
    final orb1Center = Offset(
      size.width * (0.78 + 0.08 * math.sin(angle)),
      size.height * (0.16 + 0.04 * math.cos(angle)),
    );
    final orb1Paint = Paint()
      ..shader = RadialGradient(
        colors: [
          palette.accent.withValues(alpha: palette.isDark ? 0.16 : 0.12),
          palette.accent.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: orb1Center, radius: size.width * 0.65));
    canvas.drawCircle(orb1Center, size.width * 0.65, orb1Paint);

    // 2. Subtle architectural orbital arc in the upper sky
    final arcPaint = Paint()
      ..color = palette.textPrimary.withValues(alpha: palette.isDark ? 0.045 : 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(
      Offset(size.width * 0.85, size.height * 0.18),
      size.width * (0.48 + 0.015 * math.sin(angle)),
      arcPaint,
    );

    // 3. Weather-reactive micro-particles
    if (isRain) {
      final rainPaint = Paint()
        ..color = palette.textPrimary.withValues(alpha: palette.isDark ? 0.14 : 0.12)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;

      for (int i = 0; i < 24; i++) {
        final seed = (i * 0.173) % 1.0;
        final x = ((seed + progress * 0.35) % 1.0) * size.width;
        final y = (((i * 0.291) + progress * 2.4) % 1.0) * (size.height * 0.55);
        canvas.drawLine(Offset(x, y), Offset(x - 6, y + 18), rainPaint);
      }
    } else if (palette.isDark) {
      // Subtle calm starlight dust at night/dawn/dusk
      for (int i = 0; i < 18; i++) {
        final sx = ((i * 73.1) % 100) / 100 * size.width;
        final sy = ((i * 41.7) % 100) / 100 * (size.height * 0.42);
        final twinkle = 0.25 + 0.55 * (0.5 + 0.5 * math.sin(angle * 2 + i * 1.3));
        final starPaint = Paint()
          ..color = palette.textPrimary.withValues(alpha: 0.28 * twinkle);
        canvas.drawCircle(Offset(sx, sy), i % 3 == 0 ? 1.5 : 1.0, starPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _LivingSkyPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.palette != palette ||
      oldDelegate.isRain != isRain;
}
