import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

class WeatherAssetIcon extends StatelessWidget {
  const WeatherAssetIcon({
    super.key,
    required this.weatherCode,
    required this.isDay,
    this.size = 156,
  });

  final int weatherCode;
  final bool isDay;
  final double size;

  static String assetPathFor(int code, bool isDay) {
    if (code == 0) {
      return isDay ? 'assets/weather/clear-day.svg' : 'assets/weather/clear-night.svg';
    }
    if (code == 1 || code == 2) {
      return isDay
          ? 'assets/weather/partly-cloudy-day.svg'
          : 'assets/weather/partly-cloudy-night.svg';
    }
    if (code == 3) return 'assets/weather/cloudy.svg';
    if (code == 45 || code == 48) return 'assets/weather/fog.svg';
    if (code >= 51 && code <= 57) return 'assets/weather/drizzle.svg';
    if ((code >= 61 && code <= 67) || (code >= 80 && code <= 82) || (code >= 71 && code <= 86)) {
      return 'assets/weather/rain.svg';
    }
    if (code >= 95) return 'assets/weather/thunderstorms-rain.svg';
    return isDay
        ? 'assets/weather/partly-cloudy-day.svg'
        : 'assets/weather/partly-cloudy-night.svg';
  }

  @override
  Widget build(BuildContext context) {
    return SvgPicture.asset(
      assetPathFor(weatherCode, isDay),
      width: size,
      height: size,
      fit: BoxFit.contain,
    );
  }
}
