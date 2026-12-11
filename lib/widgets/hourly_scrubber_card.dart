import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../services/weather_service.dart';
import '../theme/atmospheric_theme.dart';
import 'liquid_glass.dart';
import 'weather_asset.dart';

/// Continuous 24-hour interactive timeline scrubber with readable anchor icons
/// and temperature values directly on the curve.
class HourlyScrubberCard extends StatefulWidget {
  const HourlyScrubberCard({
    super.key,
    required this.palette,
    required this.hours,
  });

  final AtmosphericPalette palette;
  final List<HourlyPoint> hours;

  @override
  State<HourlyScrubberCard> createState() => _HourlyScrubberCardState();
}

class _HourlyScrubberCardState extends State<HourlyScrubberCard> {
  final ValueNotifier<double> _position = ValueNotifier<double>(0.0);

  @override
  void dispose() {
    _position.dispose();
    super.dispose();
  }

  void _updateFromLocalX(double dx, double width) {
    if (width <= 0) return;
    _position.value = (dx / width).clamp(0.0, 1.0);
  }

  List<int> _anchorIndices(int count) {
    if (count <= 5) return List.generate(count, (i) => i);
    final step = (count - 1) / 4;
    return [
      0,
      step.round(),
      (step * 2).round(),
      (step * 3).round(),
      count - 1,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    if (widget.hours.length < 2) return const SizedBox.shrink();

    final count = widget.hours.length;
    final minT = widget.hours.map((e) => e.temp).reduce(math.min);
    final maxT = widget.hours.map((e) => e.temp).reduce(math.max);
    final anchors = _anchorIndices(count);

    return LiquidGlass(
      palette: p,
      borderRadius: 28,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: ValueListenableBuilder<double>(
        valueListenable: _position,
        builder: (context, pos, _) {
          final exactIdx = pos * (count - 1);
          final idx = exactIdx.round().clamp(0, count - 1);
          final point = widget.hours[idx];

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'PRÓXIMAS 24 HORAS',
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: p.textSecondary,
                    ),
                  ),
                  Text(
                    'Arraste o gráfico',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w500,
                      color: p.textMuted,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // Live continuous readout strip
              Row(
                children: [
                  WeatherAssetIcon(
                    weatherCode: point.weatherCode,
                    isDay: point.isDay,
                    size: 40,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              point.hourLabel,
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: p.accent,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              '${point.temp.round()}°',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 22,
                                fontWeight: FontWeight.w700,
                                color: p.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              'Sens. ${point.apparentTemp.round()}°',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                color: p.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${WeatherService.wmoShortLabel(point.weatherCode)} · Chuva ${point.rainProb}%${point.rainMm > 0 ? ' (${point.rainMm.toStringAsFixed(1)} mm)' : ''}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w500,
                            color: p.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 12),

              // Continuous Interactive Drag Canvas with temperature labels on the curve
              LayoutBuilder(
                builder: (context, constraints) {
                  final w = constraints.maxWidth;
                  return GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTapDown: (d) => _updateFromLocalX(d.localPosition.dx, w),
                    onHorizontalDragStart: (d) => _updateFromLocalX(d.localPosition.dx, w),
                    onHorizontalDragUpdate: (d) => _updateFromLocalX(d.localPosition.dx, w),
                    child: SizedBox(
                      height: 118,
                      width: double.infinity,
                      child: CustomPaint(
                        painter: _ContinuousCurvePainter(
                          hours: widget.hours,
                          anchors: anchors,
                          position: pos,
                          minT: minT,
                          maxT: maxT,
                          accent: p.accent,
                          textColor: p.textPrimary,
                          mutedColor: p.textMuted,
                          rainColor: p.isDark
                              ? const Color(0xFF60A5FA)
                              : const Color(0xFF2563EB),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}

class _ContinuousCurvePainter extends CustomPainter {
  _ContinuousCurvePainter({
    required this.hours,
    required this.anchors,
    required this.position,
    required this.minT,
    required this.maxT,
    required this.accent,
    required this.textColor,
    required this.mutedColor,
    required this.rainColor,
  });

  final List<HourlyPoint> hours;
  final List<int> anchors;
  final double position;
  final double minT;
  final double maxT;
  final Color accent;
  final Color textColor;
  final Color mutedColor;
  final Color rainColor;

  @override
  void paint(Canvas canvas, Size size) {
    final span = math.max(1.5, maxT - minT);
    const padX = 14.0;
    const topY = 26.0;
    final bottomY = size.height - 26.0;
    final usableW = size.width - padX * 2;

    final pts = <Offset>[];
    for (int i = 0; i < hours.length; i++) {
      final t = i / (hours.length - 1);
      final x = padX + t * usableW;
      final norm = (hours[i].temp - minT) / span;
      final y = bottomY - norm * (bottomY - topY);
      pts.add(Offset(x, y));

      if (hours[i].rainProb >= 15) {
        final barH = (hours[i].rainProb / 100.0) * 24.0;
        final barPaint = Paint()
          ..color = rainColor.withValues(alpha: 0.28)
          ..strokeWidth = 4
          ..strokeCap = StrokeCap.round;
        canvas.drawLine(Offset(x, bottomY + 4), Offset(x, bottomY + 4 - barH), barPaint);
      }
    }

    final path = Path()..moveTo(pts.first.dx, pts.first.dy);
    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final cx = (p0.dx + p1.dx) / 2;
      path.cubicTo(cx, p0.dy, cx, p1.dy, p1.dx, p1.dy);
    }

    final fillPath = Path.from(path)
      ..lineTo(pts.last.dx, bottomY + 6)
      ..lineTo(pts.first.dx, bottomY + 6)
      ..close();

    final fillPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [accent.withValues(alpha: 0.28), accent.withValues(alpha: 0.0)],
      ).createShader(Rect.fromLTWH(0, topY, size.width, bottomY - topY + 6));
    canvas.drawPath(fillPath, fillPaint);

    final strokePaint = Paint()
      ..color = accent
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.6
      ..strokeCap = StrokeCap.round;
    canvas.drawPath(path, strokePaint);

    // Draw crisp temperature + hour labels at the 5 anchor points
    for (final ai in anchors) {
      final pt = pts[ai];
      canvas.drawCircle(pt, 2.8, Paint()..color = textColor.withValues(alpha: 0.8));

      final tempTp = TextPainter(
        text: TextSpan(
          text: '${hours[ai].temp.round()}°',
          style: GoogleFonts.spaceGrotesk(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: textColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final tx = pt.dx.clamp(tempTp.width / 2, size.width - tempTp.width / 2);
      tempTp.paint(canvas, Offset(tx - tempTp.width / 2, pt.dy - 21));

      final hourTp = TextPainter(
        text: TextSpan(
          text: hours[ai].hourLabel,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 10.5,
            fontWeight: FontWeight.w600,
            color: mutedColor,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final hx = pt.dx.clamp(hourTp.width / 2, size.width - hourTp.width / 2);
      hourTp.paint(canvas, Offset(hx - hourTp.width / 2, size.height - 14));
    }

    // Active draggable needle + glowing thumb
    final exactIdx = position * (pts.length - 1);
    final low = exactIdx.floor().clamp(0, pts.length - 1);
    final high = exactIdx.ceil().clamp(0, pts.length - 1);
    final frac = exactIdx - low;
    final activeOffset = Offset.lerp(pts[low], pts[high], frac)!;

    canvas.drawLine(
      Offset(activeOffset.dx, 6),
      Offset(activeOffset.dx, bottomY + 6),
      Paint()
        ..color = textColor.withValues(alpha: 0.42)
        ..strokeWidth = 1.4,
    );
    canvas.drawCircle(activeOffset, 10, Paint()..color = accent.withValues(alpha: 0.25));
    canvas.drawCircle(activeOffset, 5.2, Paint()..color = accent);
    canvas.drawCircle(
      activeOffset,
      5.2,
      Paint()
        ..color = textColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8,
    );
  }

  @override
  bool shouldRepaint(covariant _ContinuousCurvePainter oldDelegate) =>
      oldDelegate.position != position || oldDelegate.hours != hours || oldDelegate.accent != accent;
}
