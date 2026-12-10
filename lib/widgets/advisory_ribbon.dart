import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../theme/atmospheric_theme.dart';
import 'ui_icon.dart';

/// Unique, non-generic expandable advisory ribbon.
/// Replaces repetitive stacked boxes with a sleek, tactile editorial strip.
class AdvisoryRibbon extends StatefulWidget {
  const AdvisoryRibbon({
    super.key,
    required this.palette,
    required this.alerts,
  });

  final AtmosphericPalette palette;
  final List<SmartAlert> alerts;

  @override
  State<AdvisoryRibbon> createState() => _AdvisoryRibbonState();
}

class _AdvisoryRibbonState extends State<AdvisoryRibbon>
    with SingleTickerProviderStateMixin {
  int _activeIndex = 0;
  bool _expanded = false;
  late final AnimationController _pulse;

  @override
  void initState() {
    super.initState();
    _pulse = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant AdvisoryRibbon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_activeIndex >= widget.alerts.length) {
      _activeIndex = 0;
    }
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  Color _colorFor(SmartAlert alert) {
    final p = widget.palette;
    if (alert.kind == AlertKind.heat) {
      return alert.severity == AlertSeverity.severe ? p.alertSevere : p.alertHeat;
    }
    return switch (alert.severity) {
      AlertSeverity.severe => p.alertSevere,
      AlertSeverity.warning => p.alertWarning,
      AlertSeverity.attention => p.alertAttention,
      AlertSeverity.safe => p.alertSafe,
    };
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;
    if (widget.alerts.isEmpty) {
      return const SizedBox.shrink();
    }

    final alert = widget.alerts[_activeIndex];
    final accent = _colorFor(alert);

    return GestureDetector(
      onTap: () => setState(() => _expanded = !_expanded),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        curve: Curves.easeOutCubic,
        decoration: BoxDecoration(
          color: p.surfaceStrong,
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(22),
            bottomLeft: Radius.circular(22),
            bottomRight: Radius.circular(22),
          ),
          border: Border.all(color: accent.withValues(alpha: 0.42), width: 1.1),
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.only(
            topLeft: Radius.circular(6),
            topRight: Radius.circular(22),
            bottomLeft: Radius.circular(22),
            bottomRight: Radius.circular(22),
          ),
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Animated vertical breathing accent bar
                AnimatedBuilder(
                  animation: _pulse,
                  builder: (_, _) => Container(
                    width: 4.5,
                    color: accent.withValues(alpha: 0.55 + 0.45 * _pulse.value),
                  ),
                ),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: accent.withValues(alpha: 0.16),
                                borderRadius: BorderRadius.circular(99),
                              ),
                              child: Text(
                                '${alert.tag.toUpperCase()} · ${alert.shortBadge}',
                                style: GoogleFonts.spaceGrotesk(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.7,
                                  color: accent,
                                ),
                              ),
                            ),
                            const Spacer(),
                            if (widget.alerts.length > 1)
                              GestureDetector(
                                onTap: () => setState(() {
                                  _activeIndex = (_activeIndex + 1) % widget.alerts.length;
                                }),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: p.surface,
                                    borderRadius: BorderRadius.circular(99),
                                  ),
                                  child: Text(
                                    '${_activeIndex + 1}/${widget.alerts.length}',
                                    style: GoogleFonts.spaceGrotesk(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: p.textSecondary,
                                    ),
                                  ),
                                ),
                              ),
                            const SizedBox(width: 6),
                            AnimatedRotation(
                              turns: _expanded ? 0.25 : 0.0,
                              duration: const Duration(milliseconds: 220),
                              child: UiIcon('chevron-right', size: 15, color: p.textMuted),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          alert.title,
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                            height: 1.2,
                            color: p.textPrimary,
                          ),
                        ),
                        AnimatedSize(
                          duration: const Duration(milliseconds: 260),
                          curve: Curves.easeOutCubic,
                          alignment: Alignment.topLeft,
                          child: _expanded
                              ? Padding(
                                  padding: const EdgeInsets.only(top: 6),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        alert.description,
                                        style: GoogleFonts.plusJakartaSans(
                                          fontSize: 13,
                                          height: 1.4,
                                          color: p.textSecondary,
                                        ),
                                      ),
                                      if (alert.source != null) ...[
                                        const SizedBox(height: 6),
                                        Text(
                                          alert.source!,
                                          style: GoogleFonts.plusJakartaSans(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: p.textMuted,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                )
                              : const SizedBox.shrink(),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
