import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../services/weather_service.dart';
import '../theme/atmospheric_theme.dart';
import 'liquid_glass.dart';
import 'ui_icon.dart';
import 'weather_asset.dart';

Future<void> showDayDetailSheet(
  BuildContext context, {
  required AtmosphericPalette palette,
  required DailyPoint day,
  required int dayIndex,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (ctx) => _DayDetailSheet(
      palette: palette,
      day: day,
      dayIndex: dayIndex,
    ),
  );
}

class _DayDetailSheet extends StatelessWidget {
  const _DayDetailSheet({
    required this.palette,
    required this.day,
    required this.dayIndex,
  });

  final AtmosphericPalette palette;
  final DailyPoint day;
  final int dayIndex;

  String _fullDayTitle() {
    final parts = day.dateIso.split('-').map(int.parse).toList();
    final dt = DateTime(parts[0], parts[1], parts[2]);
    const names = [
      'Segunda-feira',
      'Terça-feira',
      'Quarta-feira',
      'Quinta-feira',
      'Sexta-feira',
      'Sábado',
      'Domingo',
    ];
    final dateStr = '${dt.day.toString().padLeft(2, '0')}/${dt.month.toString().padLeft(2, '0')}';
    if (dayIndex == 0) return 'Hoje · $dateStr';
    if (dayIndex == 1) return 'Amanhã · $dateStr';
    return '${names[dt.weekday - 1]} · $dateStr';
  }

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final bgTop = p.isDark
        ? p.bgMid.withValues(alpha: 0.90)
        : Colors.white.withValues(alpha: 0.90);
    final bgBottom = p.isDark
        ? p.bgTop.withValues(alpha: 0.96)
        : p.bgMid.withValues(alpha: 0.96);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 30),
          decoration: BoxDecoration(
            borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [bgTop, bgBottom],
            ),
            border: Border(
              top: BorderSide(
                color: p.isDark
                    ? Colors.white.withValues(alpha: 0.25)
                    : Colors.white.withValues(alpha: 0.95),
                width: 1.2,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Handle
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.borderSubtle,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 18),

                // Header Row
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _fullDayTitle(),
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.4,
                              color: p.accent,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            WeatherService.wmoShortLabel(day.weatherCode),
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 25,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Máx ${day.tempMax.round()}° · Mín ${day.tempMin.round()}° · Sensação até ${day.apparentMax.round()}°',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13,
                              fontWeight: FontWeight.w500,
                              color: p.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    WeatherAssetIcon(
                      weatherCode: day.weatherCode,
                      isDay: true,
                      size: 74,
                    ),
                  ],
                ),

                const SizedBox(height: 16),

                // Plain-language day summary & tip
                LiquidGlass(
                  palette: p,
                  borderRadius: 20,
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    WeatherService.dayGuidance(day),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      height: 1.4,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                    ),
                  ),
                ),

                const SizedBox(height: 14),

                // 2x2 Detailed Stats Grid
                Row(
                  children: [
                    Expanded(
                      child: _statTile(
                        p,
                        icon: 'droplet',
                        label: 'Chuva',
                        value: '${day.rainProbMax}%',
                        sub: '${day.rainSum.toStringAsFixed(1)} mm previstos',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _statTile(
                        p,
                        icon: 'cloud-sun',
                        label: 'Índice UV máx.',
                        value: day.uvMax.toStringAsFixed(1),
                        sub: WeatherService.uvLabel(day.uvMax),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _statTile(
                        p,
                        icon: 'wind',
                        label: 'Vento máx.',
                        value: '${day.windMax.round()} km/h',
                        sub: day.windMax >= 35 ? 'Vento forte' : 'Vento moderado',
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _statTile(
                        p,
                        icon: 'gauge',
                        label: 'Sol do dia',
                        value: '${day.sunriseTime} – ${day.sunsetTime}',
                        sub: 'Nascer e pôr do sol',
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _statTile(
    AtmosphericPalette p, {
    required String icon,
    required String label,
    required String value,
    required String sub,
  }) {
    return LiquidGlass(
      palette: p,
      borderRadius: 20,
      padding: const EdgeInsets.all(13),
      blur: 12,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UiIcon(icon, size: 15, color: p.accent),
              const SizedBox(width: 6),
              Text(
                label,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: p.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 16.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}
