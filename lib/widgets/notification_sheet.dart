import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../services/notification_service.dart';
import '../theme/atmospheric_theme.dart';
import 'liquid_glass.dart';

Future<void> showNotificationSheet(
  BuildContext context, {
  required AtmosphericPalette palette,
  required SavedLocation location,
  required WeatherSnapshot? snapshot,
}) {
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (ctx) => _NotificationSheet(
      palette: palette,
      location: location,
      snapshot: snapshot,
    ),
  );
}

class _NotificationSheet extends StatelessWidget {
  const _NotificationSheet({
    required this.palette,
    required this.location,
    required this.snapshot,
  });

  final AtmosphericPalette palette;
  final SavedLocation location;
  final WeatherSnapshot? snapshot;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final bgTop = p.isDark
        ? p.bgMid.withValues(alpha: 0.92)
        : Colors.white.withValues(alpha: 0.92);
    final bgBottom = p.isDark
        ? p.bgTop.withValues(alpha: 0.97)
        : p.bgMid.withValues(alpha: 0.97);

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(top: Radius.circular(34)),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 14, 22, 28),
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
                    ? Colors.white.withValues(alpha: 0.24)
                    : Colors.white.withValues(alpha: 0.95),
                width: 1.2,
              ),
            ),
          ),
          child: SafeArea(
            top: false,
            child: ValueListenableBuilder<NotificationPrefs>(
              valueListenable: NotificationService.instance.prefs,
              builder: (context, prefs, _) {
                return Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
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
                    Text(
                      'Notificações de Alerta',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: p.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Monitoramento automático a cada 15 min para ${location.name}.',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        color: p.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 16),

                    LiquidGlass(
                      palette: p,
                      borderRadius: 22,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                      blur: 12,
                      child: Column(
                        children: [
                          _toggleRow(
                            p,
                            title: 'Chuva nos próximos 15–60 min',
                            sub: 'Avisa chegada e intensidade (leve, moderada ou forte)',
                            value: prefs.rainEnabled,
                            onChanged: (v) => NotificationService.instance
                                .updatePrefs(prefs.copyWith(rainEnabled: v)),
                          ),
                          Divider(height: 1, color: p.borderSubtle),
                          _toggleRow(
                            p,
                            title: 'Calor intenso e sol forte',
                            sub: 'Avisa sensação térmica alta e UV forte',
                            value: prefs.heatEnabled,
                            onChanged: (v) => NotificationService.instance
                                .updatePrefs(prefs.copyWith(heatEnabled: v)),
                          ),
                          Divider(height: 1, color: p.borderSubtle),
                          _toggleRow(
                            p,
                            title: 'Avisos oficiais (INMET)',
                            sub: 'Boletins recentes emitidos para o seu estado',
                            value: prefs.officialEnabled,
                            onChanged: (v) => NotificationService.instance
                                .updatePrefs(prefs.copyWith(officialEnabled: v)),
                          ),
                        ],
                      ),
                    ),

                    if (snapshot != null) ...[
                      const SizedBox(height: 16),
                      SizedBox(
                        width: double.infinity,
                        child: GestureDetector(
                          onTap: () {
                            Navigator.pop(context);
                            NotificationService.instance.evaluateAndNotify(
                              location: location,
                              snapshot: snapshot!,
                              force: true,
                            );
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 14),
                            decoration: BoxDecoration(
                              color: p.accent,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Center(
                              child: Text(
                                'Verificar alertas agora',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: p.accentInk,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  Widget _toggleRow(
    AtmosphericPalette p, {
    required String title,
    required String sub,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  sub,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeThumbColor: p.accentInk,
            activeTrackColor: p.accent,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
