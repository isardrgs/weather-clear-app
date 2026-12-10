import 'package:flutter/material.dart';

enum DayPhase { auto, dawn, morning, afternoon, dusk, night }

class AtmosphericPalette {
  const AtmosphericPalette({
    required this.phase,
    required this.label,
    required this.subtitle,
    required this.isDark,
    required this.bgTop,
    required this.bgMid,
    required this.bgBottom,
    required this.surface,
    required this.surfaceStrong,
    required this.borderSubtle,
    required this.borderStrong,
    required this.textPrimary,
    required this.textSecondary,
    required this.textMuted,
    required this.accent,
    required this.accentInk,
    required this.invertBg,
    required this.invertText,
    required this.invertMuted,
    required this.invertLine,
    required this.alertSafe,
    required this.alertAttention,
    required this.alertWarning,
    required this.alertSevere,
    required this.alertHeat,
  });

  final DayPhase phase;
  final String label;
  final String subtitle;
  final bool isDark;

  final Color bgTop;
  final Color bgMid;
  final Color bgBottom;

  final Color surface;
  final Color surfaceStrong;
  final Color borderSubtle;
  final Color borderStrong;

  // High-contrast WCAG AA/AAA text hierarchy
  final Color textPrimary;
  final Color textSecondary;
  final Color textMuted;

  final Color accent;
  final Color accentInk;

  // Signature high-contrast inverted 24h card (Ref 4)
  final Color invertBg;
  final Color invertText;
  final Color invertMuted;
  final Color invertLine;

  // Theme-adapted semantic alert colors (ensuring >= 4.5:1 contrast on light & dark)
  final Color alertSafe;
  final Color alertAttention;
  final Color alertWarning;
  final Color alertSevere;
  final Color alertHeat;

  static DayPhase detectPhase([DateTime? now]) {
    final dt = now ?? DateTime.now();
    final hour = dt.hour + dt.minute / 60.0;
    if (hour >= 5 && hour < 8) return DayPhase.dawn;
    if (hour >= 8 && hour < 12) return DayPhase.morning;
    if (hour >= 12 && hour < 17) return DayPhase.afternoon;
    if (hour >= 17 && hour < 19.5) return DayPhase.dusk;
    return DayPhase.night;
  }

  static AtmosphericPalette forPhase(DayPhase selected) {
    final resolved = selected == DayPhase.auto ? detectPhase() : selected;
    return switch (resolved) {
      DayPhase.dawn => dawn,
      DayPhase.morning => morning,
      DayPhase.afternoon => afternoon,
      DayPhase.dusk => dusk,
      DayPhase.night || DayPhase.auto => night,
    };
  }

  /// 1. ALVORADA (05h–08h) — Ardósia Mineral & Cobre Suave
  static const dawn = AtmosphericPalette(
    phase: DayPhase.dawn,
    label: 'Alvorada',
    subtitle: 'Ardósia & Cobre',
    isDark: true,
    bgTop: Color(0xFF131824),
    bgMid: Color(0xFF212031),
    bgBottom: Color(0xFF30232F),
    surface: Color(0x1FFFF8F2),
    surfaceStrong: Color(0x2EFFF8F2),
    borderSubtle: Color(0x36FFECE0),
    borderStrong: Color(0x88F0A57E),
    textPrimary: Color(0xFFFAF5F0),
    textSecondary: Color(0xDEFAF5F0), // ~87%
    textMuted: Color(0xBAFAF5F0),     // ~73% WCAG AA
    accent: Color(0xFFF2A57E),
    accentInk: Color(0xFF1A1214),
    invertBg: Color(0xFFF6ECE3),
    invertText: Color(0xFF181520),
    invertMuted: Color(0xBA181520),
    invertLine: Color(0xFFB8542A),
    alertSafe: Color(0xFF5AD8AF),
    alertAttention: Color(0xFFF5C451),
    alertWarning: Color(0xFFF5935A),
    alertSevere: Color(0xFFFF6B78),
    alertHeat: Color(0xFFFF8E53),
  );

  /// 2. MANHÃ (08h–12h) — Porcelana Mineral & Verde-Petróleo
  static const morning = AtmosphericPalette(
    phase: DayPhase.morning,
    label: 'Manhã',
    subtitle: 'Porcelana & Petróleo',
    isDark: false,
    bgTop: Color(0xFFF4F2EC),
    bgMid: Color(0xFFEBEFED),
    bgBottom: Color(0xFFE0EAE8),
    surface: Color(0xD9FFFFFF),
    surfaceStrong: Color(0xF5FFFFFF),
    borderSubtle: Color(0x2911222A),
    borderStrong: Color(0x70155A59),
    textPrimary: Color(0xFF0E1D24),
    textSecondary: Color(0xD60E1D24), // ~84%
    textMuted: Color(0xAD0E1D24),     // ~68% WCAG AA
    accent: Color(0xFF145E5D),
    accentInk: Color(0xFFFFFFFF),
    invertBg: Color(0xFF112129),
    invertText: Color(0xFFF4F8F8),
    invertMuted: Color(0xC2F4F8F8),
    invertLine: Color(0xFF6FD6C8),
    alertSafe: Color(0xFF137356),
    alertAttention: Color(0xFF965D00),
    alertWarning: Color(0xFFB54412),
    alertSevere: Color(0xFFB51D2D),
    alertHeat: Color(0xFFC23E0E),
  );

  /// 3. TARDE (12h–17h) — Calcário Solar & Âmbar Profundo
  static const afternoon = AtmosphericPalette(
    phase: DayPhase.afternoon,
    label: 'Tarde',
    subtitle: 'Calcário & Âmbar',
    isDark: false,
    bgTop: Color(0xFFF5F0E7),
    bgMid: Color(0xFFEDEBE5),
    bgBottom: Color(0xFFE2E7EF),
    surface: Color(0xDCFFFDF9),
    surfaceStrong: Color(0xF7FFFDF9),
    borderSubtle: Color(0x29162032),
    borderStrong: Color(0x75B05118),
    textPrimary: Color(0xFF121B2B),
    textSecondary: Color(0xD6121B2B),
    textMuted: Color(0xAD121B2B),
    accent: Color(0xFFB35219),
    accentInk: Color(0xFFFFFFFF),
    invertBg: Color(0xFF152033),
    invertText: Color(0xFFF8F5EF),
    invertMuted: Color(0xC2F8F5EF),
    invertLine: Color(0xFFF2A463),
    alertSafe: Color(0xFF137356),
    alertAttention: Color(0xFF965D00),
    alertWarning: Color(0xFFB54412),
    alertSevere: Color(0xFFB51D2D),
    alertHeat: Color(0xFFC23E0E),
  );

  /// 4. CREPÚSCULO (17h–19h30) — Vinho Noturno & Ouro Crepuscular
  static const dusk = AtmosphericPalette(
    phase: DayPhase.dusk,
    label: 'Crepúsculo',
    subtitle: 'Vinho & Âmbar',
    isDark: true,
    bgTop: Color(0xFF19121E),
    bgMid: Color(0xFF291A25),
    bgBottom: Color(0xFF3A2128),
    surface: Color(0x1FFFF2E6),
    surfaceStrong: Color(0x30FFF2E6),
    borderSubtle: Color(0x36FFE0C6),
    borderStrong: Color(0x88F4AE62),
    textPrimary: Color(0xFFFCF6F0),
    textSecondary: Color(0xDEFCF6F0),
    textMuted: Color(0xBAFCF6F0),
    accent: Color(0xFFF4AE62),
    accentInk: Color(0xFF1E1116),
    invertBg: Color(0xFFF7EAE0),
    invertText: Color(0xFF1E131B),
    invertMuted: Color(0xBA1E131B),
    invertLine: Color(0xFFB84E24),
    alertSafe: Color(0xFF5AD8AF),
    alertAttention: Color(0xFFF7C95C),
    alertWarning: Color(0xFFFF965E),
    alertSevere: Color(0xFFFF6E7B),
    alertHeat: Color(0xFFFF9154),
  );

  /// 5. NOITE (19h30–05h) — Obsidiana Profunda & Luar Prata-Menta
  static const night = AtmosphericPalette(
    phase: DayPhase.night,
    label: 'Noite',
    subtitle: 'Obsidiana & Luar',
    isDark: true,
    bgTop: Color(0xFF090E18),
    bgMid: Color(0xFF0E1626),
    bgBottom: Color(0xFF142034),
    surface: Color(0x1CE2F0F6),
    surfaceStrong: Color(0x2BE2F0F6),
    borderSubtle: Color(0x30D2E8F2),
    borderStrong: Color(0x807FD9C5),
    textPrimary: Color(0xFFF3F8FA),
    textSecondary: Color(0xDEF3F8FA),
    textMuted: Color(0xBAF3F8FA),
    accent: Color(0xFF7FD9C5),
    accentInk: Color(0xFF071217),
    invertBg: Color(0xFFEAF2F5),
    invertText: Color(0xFF0B1320),
    invertMuted: Color(0xBA0B1320),
    invertLine: Color(0xFF186F67),
    alertSafe: Color(0xFF5AD8AF),
    alertAttention: Color(0xFFF5C451),
    alertWarning: Color(0xFFF5935A),
    alertSevere: Color(0xFFFF6B78),
    alertHeat: Color(0xFFFF8E53),
  );
}
