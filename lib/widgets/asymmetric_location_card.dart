import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../services/weather_service.dart';
import '../theme/atmospheric_theme.dart';
import 'liquid_glass.dart';
import 'ui_icon.dart';
import 'weather_asset.dart';

/// Clean straight Liquid Glass location card for the Locais tab.
class AsymmetricLocationCard extends StatelessWidget {
  const AsymmetricLocationCard({
    super.key,
    required this.palette,
    required this.location,
    required this.snapshot,
    required this.isActive,
    required this.canDelete,
    required this.onTap,
    required this.onDelete,
  });

  final AtmosphericPalette palette;
  final SavedLocation location;
  final WeatherSnapshot? snapshot;
  final bool isActive;
  final bool canDelete;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final p = palette;
    final today = (snapshot != null && snapshot!.daily7.isNotEmpty)
        ? snapshot!.daily7.first
        : null;

    return GestureDetector(
      onTap: onTap,
      child: LiquidGlass(
        palette: p,
        borderRadius: 24,
        padding: const EdgeInsets.fromLTRB(18, 16, 16, 16),
        highlight: isActive,
        borderColor: isActive ? p.accent.withValues(alpha: 0.72) : null,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          location.displayName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w600,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                      if (isActive) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2.5),
                          decoration: BoxDecoration(
                            color: p.accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(99),
                          ),
                          child: Text(
                            'ATIVO',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 9.5,
                              fontWeight: FontWeight.w700,
                              letterSpacing: 0.9,
                              color: p.accent,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    snapshot != null
                        ? WeatherService.wmoShortLabel(snapshot!.weatherCode)
                        : 'Carregando…',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: p.textSecondary,
                    ),
                  ),
                  if (today != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Máx ${today.tempMax.round()}° · Mín ${today.tempMin.round()}°',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        color: p.textMuted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 10),
            if (snapshot != null)
              WeatherAssetIcon(
                weatherCode: snapshot!.weatherCode,
                isDay: snapshot!.isDay,
                size: 52,
              ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                if (canDelete)
                  GestureDetector(
                    onTap: onDelete,
                    behavior: HitTestBehavior.opaque,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 4, left: 8),
                      child: UiIcon('x', size: 15, color: p.textMuted),
                    ),
                  ),
                Text(
                  snapshot != null ? '${snapshot!.temp.round()}°' : '--°',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 34,
                    fontWeight: FontWeight.w500,
                    height: 0.95,
                    letterSpacing: -1.2,
                    color: p.textPrimary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
