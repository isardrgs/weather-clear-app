import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:google_fonts/google_fonts.dart';
import '../theme/atmospheric_theme.dart';
import 'liquid_glass.dart';

/// Liquid Glass card showing Sunrise, Sunset with Meteocons SVGs, and live solar arc.
class SunArcCard extends StatelessWidget {
  const SunArcCard({
    super.key,
    required this.palette,
    required this.sunriseIso,
    required this.sunsetIso,
  });

  final AtmosphericPalette palette;
  final String sunriseIso;
  final String sunsetIso;

  double _computeSunProgress() {
    try {
      final sr = DateTime.parse(sunriseIso);
      final ss = DateTime.parse(sunsetIso);
      final now = DateTime.now();
      final total = ss.difference(sr).inMinutes;
      if (total <= 0) return 0.5;
      return (now.difference(sr).inMinutes / total).clamp(0.0, 1.0);
    } catch (_) {
      return 0.5;
    }
  }

  String _hhmm(String iso) => iso.length >= 16 ? iso.substring(11, 16) : '--:--';

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final progress = _computeSunProgress();

    return LiquidGlass(
      palette: p,
      borderRadius: 24,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SvgPicture.asset(
                'assets/weather/clear-day.svg',
                width: 18,
                height: 18,
              ),
              const SizedBox(width: 6),
              Text(
                'NASCER E PÔR DO SOL',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.0,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 54,
            width: double.infinity,
            child: CustomPaint(
              painter: _SolarArcPainter(
                progress: progress,
                accent: p.accent,
                trackColor: p.borderSubtle,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  SvgPicture.asset(
                    'assets/weather/sunrise.svg',
                    width: 34,
                    height: 34,
                  ),
                  const SizedBox(width: 8),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nascer',
                        style: GoogleFonts.plusJakartaSans(fontSize: 11, color: p.textMuted),
                      ),
                      Text(
                        _hhmm(sunriseIso),
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              Row(
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        'Pôr do sol',
                        style: GoogleFonts.plusJakartaSans(fontSize: 11, color: p.textMuted),
                      ),
                      Text(
                        _hhmm(sunsetIso),
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 8),
                  SvgPicture.asset(
                    'assets/weather/sunset.svg',
                    width: 34,
                    height: 34,
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _SolarArcPainter extends CustomPainter {
  _SolarArcPainter({
    required this.progress,
    required this.accent,
    required this.trackColor,
  });

  final double progress;
  final Color accent;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 4);
    final radius = math.min(size.width / 2 - 14, size.height - 10);
    final rect = Rect.fromCircle(center: center, radius: radius);

    // Horizon line
    canvas.drawLine(
      Offset(8, size.height - 4),
      Offset(size.width - 8, size.height - 4),
      Paint()
        ..color = trackColor
        ..strokeWidth = 1.1,
    );

    // Background arc
    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.2
        ..strokeCap = StrokeCap.round,
    );

    // Active progress arc
    canvas.drawArc(
      rect,
      math.pi,
      math.pi * progress,
      false,
      Paint()
        ..color = accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round,
    );

    // Sun orb along the arc
    final angle = math.pi + math.pi * progress;
    final sunPt = Offset(
      center.dx + radius * math.cos(angle),
      center.dy + radius * math.sin(angle),
    );
    canvas.drawCircle(sunPt, 9.5, Paint()..color = accent.withValues(alpha: 0.28));
    canvas.drawCircle(sunPt, 4.8, Paint()..color = accent);
  }

  @override
  bool shouldRepaint(covariant _SolarArcPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.accent != accent;
}
