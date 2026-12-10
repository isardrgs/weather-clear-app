import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../services/weather_service.dart';
import '../theme/atmospheric_theme.dart';
import 'ui_icon.dart';
import 'weather_asset.dart';

/// Slanted asymmetric location card inspired by Ref 1 Screen 2,
/// stripped of cartoon 3D icons and elevated with real Meteocons SVGs.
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
    return GestureDetector(
      onTap: onTap,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipPath(
            clipper: _SlantedCardClipper(),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 350),
              height: 136,
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 18),
              decoration: BoxDecoration(
                color: isActive ? palette.surfaceStrong : palette.surface,
                border: Border.all(
                  color: isActive ? palette.accent : palette.borderSubtle,
                  width: isActive ? 1.4 : 1.0,
                ),
                borderRadius: BorderRadius.circular(26),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              snapshot != null ? '${snapshot!.temp.round()}°' : '--°',
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 44,
                                fontWeight: FontWeight.w400,
                                height: 0.95,
                                letterSpacing: -1.5,
                                color: palette.textPrimary,
                              ),
                            ),
                            const SizedBox(width: 10),
                            if (isActive)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: palette.accent.withValues(alpha: 0.18),
                                  borderRadius: BorderRadius.circular(99),
                                ),
                                child: Text(
                                  'ATIVO',
                                  style: GoogleFonts.spaceGrotesk(
                                    fontSize: 9.5,
                                    fontWeight: FontWeight.w700,
                                    letterSpacing: 1.0,
                                    color: palette.accent,
                                  ),
                                ),
                              ),
                          ],
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (snapshot != null && snapshot!.daily10.isNotEmpty)
                              Text(
                                'Máx ${snapshot!.daily10.first.tempMax.round()}° · Mín ${snapshot!.daily10.first.tempMin.round()}°',
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 11.5,
                                  color: palette.textMuted,
                                ),
                              ),
                            const SizedBox(height: 2),
                            Text(
                              location.displayName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 15.5,
                                fontWeight: FontWeight.w600,
                                color: palette.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        snapshot != null
                            ? WeatherService.wmoShortLabel(snapshot!.weatherCode)
                            : 'Carregando',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: palette.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          // Floating real Meteocons SVG slightly breaking the top-right silhouette (Ref 1 signature)
          if (snapshot != null)
            Positioned(
              right: 16,
              top: -14,
              child: WeatherAssetIcon(
                weatherCode: snapshot!.weatherCode,
                isDay: snapshot!.isDay,
                size: 86,
              ),
            ),
          if (canDelete)
            Positioned(
              right: 8,
              top: 8,
              child: IconButton(
                onPressed: onDelete,
                visualDensity: VisualDensity.compact,
                icon: UiIcon(
                  'x',
                  size: 16,
                  color: palette.textMuted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _SlantedCardClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    const r = 26.0;
    final path = Path()
      ..moveTo(0, r)
      ..quadraticBezierTo(0, 0, r, 3)
      ..lineTo(size.width - r, 26)
      ..quadraticBezierTo(size.width, 29, size.width, 29 + r)
      ..lineTo(size.width, size.height - r)
      ..quadraticBezierTo(size.width, size.height, size.width - r, size.height)
      ..lineTo(r, size.height)
      ..quadraticBezierTo(0, size.height, 0, size.height - r)
      ..close();
    return path;
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}
