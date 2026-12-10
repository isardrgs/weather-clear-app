import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../theme/atmospheric_theme.dart';

/// Signature inverted-contrast 24h temperature curve card (inspired by Ref 4).
class InvertedCurveCard extends StatelessWidget {
  const InvertedCurveCard({
    super.key,
    required this.palette,
    required this.hours,
  });

  final AtmosphericPalette palette;
  final List<HourlyPoint> hours;

  @override
  Widget build(BuildContext context) {
    final samples = <HourlyPoint>[];
    for (int i = 0; i < math.min(24, hours.length); i += 3) {
      samples.add(hours[i]);
    }
    if (samples.length < 2) return const SizedBox.shrink();

    final minT = samples.map((e) => e.temp).reduce(math.min);
    final maxT = samples.map((e) => e.temp).reduce(math.max);

    return AnimatedContainer(
      duration: const Duration(milliseconds: 550),
      curve: Curves.easeOutCubic,
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 16),
      decoration: BoxDecoration(
        color: palette.invertBg,
        borderRadius: BorderRadius.circular(26),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'PRÓXIMAS 24 HORAS',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.3,
                  color: palette.invertMuted,
                ),
              ),
              Text(
                '${minT.round()}° – ${maxT.round()}°',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: palette.invertText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 92,
            width: double.infinity,
            child: CustomPaint(
              painter: _SplineCurvePainter(
                points: samples,
                lineColor: palette.invertLine,
                textColor: palette.invertText,
                mutedColor: palette.invertMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SplineCurvePainter extends CustomPainter {
  _SplineCurvePainter({
    required this.points,
    required this.lineColor,
    required this.textColor,
    required this.mutedColor,
  });

  final List<HourlyPoint> points;
  final Color lineColor;
  final Color textColor;
  final Color mutedColor;

  @override
  void paint(Canvas canvas, Size size) {
    final temps = points.map((e) => e.temp).toList();
    final minT = temps.reduce(math.min);
    final maxT = temps.reduce(math.max);
    final span = math.max(1.0, maxT - minT);

    const padX = 16.0;
    const topY = 24.0;
    final bottomY = size.height - 24.0;

    final offsets = <Offset>[];
    for (int i = 0; i < points.length; i++) {
      final x = padX + (i / (points.length - 1)) * (size.width - padX * 2);
      final norm = (points[i].temp - minT) / span;
      final y = bottomY - norm * (bottomY - topY);
      offsets.add(Offset(x, y));
    }

    final linePath = Path()..moveTo(offsets.first.dx, offsets.first.dy);
    for (int i = 0; i < offsets.length - 1; i++) {
      final p0 = offsets[i];
      final p1 = offsets[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    final areaPath = Path.from(linePath)
      ..lineTo(offsets.last.dx, bottomY + 8)
      ..lineTo(offsets.first.dx, bottomY + 8)
      ..close();

    final areaPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [lineColor.withValues(alpha: 0.28), lineColor.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, topY, size.width, bottomY - topY + 8));

    canvas.drawPath(areaPath, areaPaint);

    final strokePaint = Paint()
      ..color = lineColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.round;

    canvas.drawPath(linePath, strokePaint);

    final dotPaint = Paint()..color = textColor;

    for (int i = 0; i < offsets.length; i++) {
      final pt = offsets[i];
      final showTemp = i == 0 || i == offsets.length - 1 || i.isOdd;
      canvas.drawCircle(pt, i == 0 ? 4.2 : 2.8, dotPaint);

      if (showTemp) {
        final tp = TextPainter(
          text: TextSpan(
            text: '${points[i].temp.round()}°',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: textColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(pt.dx - tp.width / 2, pt.dy - 19));
      }

      if (i.isEven || i == offsets.length - 1) {
        final lp = TextPainter(
          text: TextSpan(
            text: points[i].hourLabel,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: mutedColor,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        lp.paint(canvas, Offset(pt.dx - lp.width / 2, size.height - 13));
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SplineCurvePainter oldDelegate) =>
      oldDelegate.points != points || oldDelegate.lineColor != lineColor;
}
