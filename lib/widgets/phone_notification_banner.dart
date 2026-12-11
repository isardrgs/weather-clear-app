import 'dart:async';
import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../services/notification_service.dart';
import '../theme/atmospheric_theme.dart';
import 'weather_asset.dart';

/// Realistic smartphone heads-up push notification banner that drops from
/// the top edge of the phone screen, with swipe-up to dismiss and auto-hide.
class PhoneNotificationBanner extends StatefulWidget {
  const PhoneNotificationBanner({
    super.key,
    required this.palette,
  });

  final AtmosphericPalette palette;

  @override
  State<PhoneNotificationBanner> createState() => _PhoneNotificationBannerState();
}

class _PhoneNotificationBannerState extends State<PhoneNotificationBanner> {
  Timer? _autoDismiss;

  @override
  void initState() {
    super.initState();
    NotificationService.instance.activeBanner.addListener(_onBannerChanged);
  }

  @override
  void dispose() {
    _autoDismiss?.cancel();
    NotificationService.instance.activeBanner.removeListener(_onBannerChanged);
    super.dispose();
  }

  void _onBannerChanged() {
    _autoDismiss?.cancel();
    if (NotificationService.instance.activeBanner.value != null) {
      _autoDismiss = Timer(const Duration(seconds: 6), () {
        if (mounted) NotificationService.instance.dismissBanner();
      });
    }
  }

  Color _accentFor(AlertSeverity sev, AtmosphericPalette p) => switch (sev) {
        AlertSeverity.severe => const Color(0xFFFF5E6C),
        AlertSeverity.warning => const Color(0xFFFF9B52),
        AlertSeverity.attention => const Color(0xFFF6C744),
        AlertSeverity.safe => const Color(0xFF4CD6A8),
      };

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    return ValueListenableBuilder<AppNotificationItem?>(
      valueListenable: NotificationService.instance.activeBanner,
      builder: (context, item, _) {
        final visible = item != null;
        return AnimatedPositioned(
          duration: const Duration(milliseconds: 420),
          curve: visible ? Curves.easeOutBack : Curves.easeInCubic,
          top: visible ? 10 : -160,
          left: 12,
          right: 12,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 240),
            opacity: visible ? 1.0 : 0.0,
            child: item == null
                ? const SizedBox.shrink()
                : GestureDetector(
                    onVerticalDragEnd: (details) {
                      if ((details.primaryVelocity ?? 0) < -60) {
                        NotificationService.instance.dismissBanner();
                      }
                    },
                    onTap: () => NotificationService.instance.dismissBanner(),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(24),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.34),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(24),
                        child: BackdropFilter(
                          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                          child: Container(
                            padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                            decoration: BoxDecoration(
                              color: const Color(0xE8141A26),
                              borderRadius: BorderRadius.circular(24),
                              border: Border.all(
                                color: _accentFor(item.severity, p).withValues(alpha: 0.55),
                                width: 1.1,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // App Weather Icon Badge (like real Android/iOS notification)
                                Container(
                                  width: 42,
                                  height: 42,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.10),
                                    borderRadius: BorderRadius.circular(13),
                                  ),
                                  child: Center(
                                    child: WeatherAssetIcon(
                                      weatherCode: item.weatherCode,
                                      isDay: item.isDay,
                                      size: 32,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Text(
                                            'Weather Clear',
                                            style: GoogleFonts.spaceGrotesk(
                                              fontSize: 11.5,
                                              fontWeight: FontWeight.w700,
                                              color: Colors.white.withValues(alpha: 0.72),
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 6,
                                              vertical: 1.5,
                                            ),
                                            decoration: BoxDecoration(
                                              color: _accentFor(item.severity, p)
                                                  .withValues(alpha: 0.22),
                                              borderRadius: BorderRadius.circular(99),
                                            ),
                                            child: Text(
                                              item.categoryLabel,
                                              style: GoogleFonts.spaceGrotesk(
                                                fontSize: 9.5,
                                                fontWeight: FontWeight.w700,
                                                color: _accentFor(item.severity, p),
                                              ),
                                            ),
                                          ),
                                          const Spacer(),
                                          Text(
                                            'agora',
                                            style: GoogleFonts.plusJakartaSans(
                                              fontSize: 11,
                                              color: Colors.white.withValues(alpha: 0.52),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        item.title,
                                        style: GoogleFonts.spaceGrotesk(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        item.body,
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 12.5,
                                          height: 1.32,
                                          color: Colors.white.withValues(alpha: 0.84),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
          ),
        );
      },
    );
  }
}
