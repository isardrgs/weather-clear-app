import 'package:flutter/foundation.dart';
import 'package:home_widget/home_widget.dart';
import '../models/weather_models.dart';
import 'weather_service.dart';

class WidgetPayload {
  const WidgetPayload({
    required this.city,
    required this.temp,
    required this.feels,
    required this.minmax,
    required this.condition,
    required this.shortAlert,
    required this.detailAlert,
    required this.alertLevel,
    required this.rainProb,
    required this.humidity,
    required this.uv,
    required this.sun,
    required this.wind,
    required this.tomorrow,
    required this.updated,
  });

  final String city;
  final String temp;
  final String feels;
  final String minmax;
  final String condition;
  final String shortAlert;
  final String detailAlert;
  final String alertLevel; // severe | warning | attention | safe
  final String rainProb;
  final String humidity;
  final String uv;
  final String sun;
  final String wind;
  final String tomorrow;
  final String updated;
}

class WidgetSyncService {
  static const String androidProviderName = 'WeatherWidgetProvider';

  /// Computes crisp, human-friendly texts for Small, Medium, and Large Android widgets.
  static WidgetPayload buildPayload(SavedLocation location, WeatherSnapshot snap) {
    final today = snap.daily7.isNotEmpty ? snap.daily7.first : null;
    final tomorrow = snap.daily7.length > 1 ? snap.daily7[1] : null;
    final rainNowProb = snap.hourly24.isNotEmpty ? snap.hourly24.first.rainProb : 0;

    String shortAlert = 'Tempo firme';
    String detailAlert = 'Sem alertas de chuva ou calor forte nas próximas horas.';
    String alertLevel = 'safe';

    // Priority 1: 15-minute Rain Nowcast (imminent 0..75 min)
    if (snap.nowcast != null) {
      final nc = snap.nowcast!;
      shortAlert = '${nc.intensityLabel} ${nc.etaLabel}';
      detailAlert = nc.severity == AlertSeverity.severe
          ? '${nc.intensityLabel} ${nc.etaLabel} · Evite áreas abertas'
          : '${nc.intensityLabel} ${nc.etaLabel} · Leve guarda-chuva';
      alertLevel = nc.severity.name;
    } else {
      // Priority 2: Rain within next 6 hours (hourly)
      final nextRain = snap.hourly24
          .take(6)
          .where((h) => h.weatherCode >= 95 || h.rainMm >= 0.6 || h.rainProb >= 55)
          .firstOrNull;
      if (nextRain != null) {
        final isStorm = nextRain.weatherCode >= 95;
        final isHeavy = nextRain.rainMm >= 4.0;
        final kind = isStorm
            ? 'Tempestade'
            : isHeavy
                ? 'Chuva forte'
                : 'Chuva';
        shortAlert = '$kind às ${nextRain.hourLabel}';
        detailAlert = '$kind prevista às ${nextRain.hourLabel} (${nextRain.rainProb}%) · Leve guarda-chuva';
        alertLevel = isStorm || isHeavy ? 'severe' : 'attention';
      } else if (today != null && (today.apparentMax >= 36 || today.tempMax >= 35)) {
        // Priority 3: Extreme heat
        shortAlert = 'Calor extremo · ${today.tempMax.round()}°';
        detailAlert = 'Calor muito forte (sens. ${today.apparentMax.round()}°) · Hidrate-se bem';
        alertLevel = 'severe';
      } else if (today != null && (today.apparentMax >= 31 || today.tempMax >= 30)) {
        // Priority 4: Strong heat
        shortAlert = 'Calor intenso · ${today.tempMax.round()}°';
        detailAlert = 'Dia quente (até ${today.tempMax.round()}°) · Beba água e evite sol direto';
        alertLevel = 'warning';
      } else if (today != null && today.uvMax >= 8) {
        // Priority 5: Very high UV
        shortAlert = 'Sol forte · UV ${today.uvMax.round()}';
        detailAlert = 'Índice UV muito alto (${today.uvMax.round()}) · Use protetor solar';
        alertLevel = 'warning';
      } else if (snap.humidity <= 28) {
        // Priority 6: Dry air
        shortAlert = 'Ar seco · ${snap.humidity}%';
        detailAlert = 'Umidade baixa (${snap.humidity}%) · Hidrate-se ao longo do dia';
        alertLevel = 'attention';
      } else if (snap.apparentTemp <= 12) {
        // Priority 7: Cold
        shortAlert = 'Frio · sens. ${snap.apparentTemp.round()}°';
        detailAlert = 'Temperatura baixa · Leve um agasalho ao sair';
        alertLevel = 'attention';
      } else if (snap.officialAlerts.any((a) => a.isRecent)) {
        final off = snap.officialAlerts.firstWhere((a) => a.isRecent);
        shortAlert = 'INMET: ${off.title}';
        detailAlert = 'Aviso oficial INMET (${off.uf}): ${off.title}';
        alertLevel = off.severity.name;
      }
    }

    final updated =
        '${snap.updatedAt.hour.toString().padLeft(2, '0')}:${snap.updatedAt.minute.toString().padLeft(2, '0')}';

    final tomorrowLine = tomorrow != null
        ? 'Amanhã: ${tomorrow.tempMin.round()}°–${tomorrow.tempMax.round()}° · ${WeatherService.wmoShortLabel(tomorrow.weatherCode)}${tomorrow.uvMax >= 7 ? ' · UV ${tomorrow.uvMax.round()}' : ''}'
        : 'Toque para abrir a previsão completa';

    return WidgetPayload(
      city: location.name,
      temp: '${snap.temp.round()}°',
      feels: 'Sens. ${snap.apparentTemp.round()}°',
      minmax: today != null
          ? 'Máx ${today.tempMax.round()}° · Mín ${today.tempMin.round()}°'
          : 'Sensação ${snap.apparentTemp.round()}°',
      condition: WeatherService.wmoShortLabel(snap.weatherCode),
      shortAlert: shortAlert,
      detailAlert: detailAlert,
      alertLevel: alertLevel,
      rainProb: '$rainNowProb%',
      humidity: '${snap.humidity}%',
      uv: '${snap.uvIndex.round()} ${WeatherService.uvLabel(snap.uvIndex)}',
      sun: '${snap.sunriseTime}–${snap.sunsetTime}',
      wind: '${snap.windSpeed.round()} km/h',
      tomorrow: tomorrowLine,
      updated: updated,
    );
  }

  static Future<void> sync(SavedLocation location, WeatherSnapshot snap) async {
    if (kIsWeb) return;
    final p = buildPayload(location, snap);
    try {
      await Future.wait([
        HomeWidget.saveWidgetData('wc_city', p.city),
        HomeWidget.saveWidgetData('wc_temp', p.temp),
        HomeWidget.saveWidgetData('wc_feels', p.feels),
        HomeWidget.saveWidgetData('wc_minmax', p.minmax),
        HomeWidget.saveWidgetData('wc_condition', p.condition),
        HomeWidget.saveWidgetData('wc_short_alert', p.shortAlert),
        HomeWidget.saveWidgetData('wc_detail_alert', p.detailAlert),
        HomeWidget.saveWidgetData('wc_alert_level', p.alertLevel),
        HomeWidget.saveWidgetData('wc_rain', p.rainProb),
        HomeWidget.saveWidgetData('wc_humidity', p.humidity),
        HomeWidget.saveWidgetData('wc_uv', p.uv),
        HomeWidget.saveWidgetData('wc_sun', p.sun),
        HomeWidget.saveWidgetData('wc_wind', p.wind),
        HomeWidget.saveWidgetData('wc_tomorrow', p.tomorrow),
        HomeWidget.saveWidgetData('wc_updated', p.updated),
      ]);
      await HomeWidget.updateWidget(androidName: androidProviderName);
    } catch (_) {
      // Ignore on unsupported targets
    }
  }
}
