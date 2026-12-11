import 'package:aerea_weather/models/weather_models.dart';
import 'package:aerea_weather/services/notification_service.dart';
import 'package:aerea_weather/services/weather_service.dart';
import 'package:aerea_weather/services/widget_sync_service.dart';
import 'package:aerea_weather/theme/atmospheric_theme.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('White-Box: 15-min Rain Nowcast Parser', () {
    test('returns null when no precipitation in next 90 min', () {
      final result = WeatherService.parseNowcast15Min({
        'precipitation': [0.0, 0.0, 0.05, 0.0, 0.0, 0.0],
        'weather_code': [0, 1, 2, 2, 3, 3],
      });
      expect(result, isNull);
    });

    test('detects light rain arriving in 30 minutes', () {
      final result = WeatherService.parseNowcast15Min({
        'precipitation': [0.0, 0.0, 0.3, 0.2, 0.0, 0.0],
        'weather_code': [2, 3, 53, 53, 3, 2],
      });
      expect(result, isNotNull);
      expect(result!.minutesAway, 30);
      expect(result.etaLabel, 'em ~30 min');
      expect(result.intensityLabel, 'Chuva leve');
      expect(result.severity, AlertSeverity.attention);
    });

    test('detects moderate rain arriving in 15 minutes', () {
      final result = WeatherService.parseNowcast15Min({
        'precipitation': [0.0, 0.9, 1.0, 0.4, 0.0, 0.0],
        'weather_code': [3, 63, 63, 61, 3, 2],
      });
      expect(result, isNotNull);
      expect(result!.minutesAway, 15);
      expect(result.intensityLabel, 'Chuva moderada');
      expect(result.severity, AlertSeverity.warning);
    });

    test('detects active thunderstorm right now (0 min)', () {
      final result = WeatherService.parseNowcast15Min({
        'precipitation': [2.5, 1.8, 0.5, 0.0, 0.0, 0.0],
        'weather_code': [95, 95, 63, 3, 2, 1],
      });
      expect(result, isNotNull);
      expect(result!.minutesAway, 0);
      expect(result.etaLabel, 'agora');
      expect(result.isStorm, isTrue);
      expect(result.severity, AlertSeverity.severe);
    });
  });

  group('White-Box: Official INMET 24h Freshness Rule', () {
    test('alert posted 3 hours ago is recent', () {
      final alert = OfficialAlert(
        severity: AlertSeverity.warning,
        uf: 'SP',
        title: 'Chuvas Intensas',
        reason: 'Chuva forte',
        instructions: 'Evite áreas alagadas',
        postedAt: DateTime.now().subtract(const Duration(hours: 3)),
      );
      expect(alert.isRecent, isTrue);
    });

    test('alert posted 30 hours ago is NOT recent', () {
      final alert = OfficialAlert(
        severity: AlertSeverity.warning,
        uf: 'SP',
        title: 'Baixa Umidade',
        reason: 'Ar seco',
        instructions: 'Beba água',
        postedAt: DateTime.now().subtract(const Duration(hours: 30)),
      );
      expect(alert.isRecent, isFalse);
    });

    test('alert with null postedAt defaults to NOT recent', () {
      const alert = OfficialAlert(
        severity: AlertSeverity.attention,
        uf: 'SP',
        title: 'Aviso',
        reason: 'Motivo',
        instructions: 'Cuidados',
      );
      expect(alert.isRecent, isFalse);
    });
  });

  group('White-Box: Dynamic Time-of-Day Palettes', () {
    test('detectPhase maps all 5 daily intervals accurately', () {
      expect(AtmosphericPalette.detectPhase(DateTime(2026, 12, 11, 6, 30)), DayPhase.dawn);
      expect(AtmosphericPalette.detectPhase(DateTime(2026, 12, 11, 10, 0)), DayPhase.morning);
      expect(AtmosphericPalette.detectPhase(DateTime(2026, 12, 11, 14, 30)), DayPhase.afternoon);
      expect(AtmosphericPalette.detectPhase(DateTime(2026, 12, 11, 18, 0)), DayPhase.dusk);
      expect(AtmosphericPalette.detectPhase(DateTime(2026, 12, 11, 22, 0)), DayPhase.night);
      expect(AtmosphericPalette.detectPhase(DateTime(2026, 12, 11, 3, 0)), DayPhase.night);
    });
  });

  group('White-Box: Helper Labels & Cooldown', () {
    test('UV and humidity labels match human scale', () {
      expect(WeatherService.uvLabel(1.5), 'Baixo');
      expect(WeatherService.uvLabel(4.0), 'Moderado');
      expect(WeatherService.uvLabel(7.0), 'Alto');
      expect(WeatherService.uvLabel(9.5), 'Muito alto');
      expect(WeatherService.uvLabel(11.5), 'Extremo');

      expect(WeatherService.humidityLabel(20), 'Muito seco');
      expect(WeatherService.humidityLabel(35), 'Ar seco');
      expect(WeatherService.humidityLabel(60), 'Confortável');
      expect(WeatherService.humidityLabel(88), 'Muito úmido');

      expect(WeatherService.extractBrazilianUf('Goiânia, GO'), 'GO');
      expect(WeatherService.extractBrazilianUf('Campinas, São Paulo'), 'SP');
      expect(WeatherService.extractBrazilianUf('Minas Gerais'), 'MG');
      expect(WeatherService.extractBrazilianUf('RJ'), 'RJ');
    });

    test('NotificationService fires nowcast once and respects cooldown', () async {
      const loc = SavedLocation(
        id: 'test_loc',
        tag: 'Principal',
        name: 'Campinas',
        admin: 'SP',
        lat: -22.9,
        lon: -47.06,
      );
      final snap = WeatherSnapshot(
        temp: 26,
        apparentTemp: 28,
        humidity: 70,
        isDay: true,
        precipitation: 0,
        weatherCode: 3,
        pressure: 1012,
        windSpeed: 12,
        windDirection: 180,
        windGusts: 20,
        uvIndex: 4,
        dewPoint: 18,
        sunriseIso: '2026-12-11T05:20',
        sunsetIso: '2026-12-11T18:45',
        hourly24: const [],
        daily7: const [],
        officialAlerts: const [],
        analysis: const DailyAnalysis(
          severity: AlertSeverity.warning,
          badge: 'CHUVA',
          headline: 'Chuva moderada',
          todayDetail: 'Hoje chove',
          tomorrowDetail: 'Amanhã sol',
          protectionTips: ['Leve guarda-chuva'],
          sourcesLabel: 'Open-Meteo',
        ),
        nowcast: const RainNowcast(
          minutesAway: 15,
          intensityLabel: 'Chuva moderada',
          precipitationMm: 4.0,
          isStorm: false,
          severity: AlertSeverity.warning,
        ),
        sourcesUsed: const ['Open-Meteo'],
        updatedAt: DateTime.now(),
      );

      final first = await NotificationService.instance.evaluateAndNotify(
        location: loc,
        snapshot: snap,
      );
      expect(first, isTrue);
      expect(NotificationService.instance.lastDispatchedTitle, contains('em ~15 min'));

      // Second call within 2h cooldown should NOT re-fire
      final second = await NotificationService.instance.evaluateAndNotify(
        location: loc,
        snapshot: snap,
      );
      expect(second, isFalse);

      // Android Widget payload prioritizes imminent 15-min nowcast
      final widgetPayload = WidgetSyncService.buildPayload(loc, snap);
      expect(widgetPayload.shortAlert, 'Chuva moderada em ~15 min');
      expect(widgetPayload.alertLevel, 'warning');
      expect(widgetPayload.temp, '26°');
    });
  });
}
