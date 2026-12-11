import 'package:flutter/material.dart';
import '../theme/atmospheric_theme.dart';

/// Ultra-fast Liquid Glass surface (zero BackdropFilter shader overhead while scrolling).
/// Uses a specular multi-stop diagonal glass gradient + crisp refractive rim for locked 60fps.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 24,
    this.borderColor,
    this.blur = 0,
    this.highlight = false,
  });

  final AtmosphericPalette palette;
  final Widget child;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? borderColor;
  final double blur;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final isDark = palette.isDark;
    final radius = BorderRadius.circular(borderRadius);

    final topSheen = isDark
        ? Colors.white.withValues(alpha: highlight ? 0.22 : 0.14)
        : Colors.white.withValues(alpha: highlight ? 0.94 : 0.84);
    final midFill = isDark
        ? Colors.white.withValues(alpha: highlight ? 0.12 : 0.075)
        : Colors.white.withValues(alpha: highlight ? 0.78 : 0.68);
    final bottomTint = isDark
        ? palette.accent.withValues(alpha: highlight ? 0.13 : 0.05)
        : palette.accent.withValues(alpha: highlight ? 0.10 : 0.04);

    final rimColor = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: highlight ? 0.34 : 0.20)
            : Colors.white.withValues(alpha: 0.95));

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        borderRadius: radius,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [topSheen, midFill, bottomTint],
          stops: const [0.0, 0.55, 1.0],
        ),
        border: Border.all(color: rimColor, width: 1.1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.22 : 0.06),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }
}
