import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class UiIcon extends StatelessWidget {
  const UiIcon(
    this.name, {
    super.key,
    required this.color,
    this.size = 18,
  });

  final String name;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      'assets/ui/$name.svg',
      width: size,
      height: size,
      colorFilter: ColorFilter.mode(color, BlendMode.srcIn),
    );
  }
}
