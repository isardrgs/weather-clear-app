import 'package:flutter/material.dart';
import '../theme/atmospheric_theme.dart';

/// Zero-overhead static atmospheric backdrop that adapts to weather & time of day
/// without continuous 60fps repaints during scrolling.
class LivingSky extends StatelessWidget {
  const LivingSky({
    super.key,
    required this.palette,
    required this.weatherCode,
  });

  final AtmosphericPalette palette;
  final int weatherCode;

  bool get _isRain =>
      (weatherCode >= 51 && weatherCode <= 67) ||
      (weatherCode >= 80 && weatherCode <= 99);

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _StaticSkyPainter(
            palette: palette,
            isRain: _isRain,
          ),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _StaticSkyPainter extends CustomPainter {
  const _StaticSkyPainter({
    required this.palette,
    required this.isRain,
  });

  final AtmosphericPalette palette;
  final bool isRain;

  @override
  void paint(Canvas canvas, Size size) {
    final orbCenter = Offset(size.width * 0.80, size.height * 0.14);
    final orbPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          palette.accent.withValues(alpha: palette.isDark ? 0.16 : 0.12),
          palette.accent.withValues(alpha: 0.0),
        ],
      ).createShader(Rect.fromCircle(center: orbCenter, radius: size.width * 0.62));
    canvas.drawCircle(orbCenter, size.width * 0.62, orbPaint);

    final arcPaint = Paint()
      ..color = palette.textPrimary.withValues(alpha: palette.isDark ? 0.045 : 0.05)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0;
    canvas.drawCircle(
      Offset(size.width * 0.86, size.height * 0.16),
      size.width * 0.48,
      arcPaint,
    );

    if (isRain) {
      final rainPaint = Paint()
        ..color = palette.textPrimary.withValues(alpha: palette.isDark ? 0.12 : 0.10)
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round;
      for (int i = 0; i < 16; i++) {
        final x = ((i * 0.173 + 0.08) % 1.0) * size.width;
        final y = ((i * 0.291 + 0.05) % 1.0) * (size.height * 0.45);
        canvas.drawLine(Offset(x, y), Offset(x - 5, y + 16), rainPaint);
      }
    } else if (palette.isDark) {
      final starPaint = Paint()..color = palette.textPrimary.withValues(alpha: 0.22);
      for (int i = 0; i < 14; i++) {
        final sx = ((i * 73.1) % 100) / 100 * size.width;
        final sy = ((i * 41.7) % 100) / 100 * (size.height * 0.38);
        canvas.drawCircle(Offset(sx, sy), i % 3 == 0 ? 1.4 : 1.0, starPaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _StaticSkyPainter oldDelegate) =>
      oldDelegate.palette != palette || oldDelegate.isRain != isRain;
}
