import 'dart:ui';
import 'package:flutter/material.dart';
import '../theme/atmospheric_theme.dart';

/// Performance-optimized Liquid Glass container with specular top-left sheen,
/// frosted backdrop blur, and crisp refractive rim.
class LiquidGlass extends StatelessWidget {
  const LiquidGlass({
    super.key,
    required this.palette,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderRadius = 24,
    this.borderColor,
    this.blur = 16,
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
        : Colors.white.withValues(alpha: highlight ? 0.92 : 0.80);
    final midFill = isDark
        ? Colors.white.withValues(alpha: highlight ? 0.11 : 0.065)
        : Colors.white.withValues(alpha: highlight ? 0.68 : 0.56);
    final bottomTint = isDark
        ? palette.accent.withValues(alpha: highlight ? 0.12 : 0.04)
        : palette.accent.withValues(alpha: highlight ? 0.09 : 0.03);

    final rimColor = borderColor ??
        (isDark
            ? Colors.white.withValues(alpha: highlight ? 0.34 : 0.20)
            : Colors.white.withValues(alpha: 0.92));

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.26 : 0.07),
              blurRadius: 24,
              offset: const Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: Container(
              padding: padding,
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [topSheen, midFill, bottomTint],
                  stops: const [0.0, 0.52, 1.0],
                ),
                border: Border.all(color: rimColor, width: 1.15),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
