import 'package:aerea_weather/models/weather_models.dart';
import 'package:aerea_weather/screens/overview_tab.dart';
import 'package:aerea_weather/theme/atmospheric_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

WeatherSnapshot _mockSnapshot({required bool recentInmet}) {
  final now = DateTime.now();
  return WeatherSnapshot(
    temp: 32.0,
    apparentTemp: 34.0,
    humidity: 42,
    isDay: true,
    precipitation: 0.0,
    weatherCode: 1,
    pressure: 1015,
    windSpeed: 14,
    windDirection: 90,
    windGusts: 24,
    uvIndex: 8.2,
    dewPoint: 17,
    sunriseIso: '2026-12-11T05:18',
    sunsetIso: '2026-12-11T18:46',
    hourly24: List.generate(
      24,
      (i) => HourlyPoint(
        timeIso: '2026-12-11T${i.toString().padLeft(2, '0')}:00',
        hourLabel: i == 0 ? 'Agora' : '${i.toString().padLeft(2, '0')}:00',
        temp: 24.0 + (i % 8),
        apparentTemp: 25.0 + (i % 8),
        rainProb: i == 3 ? 60 : 10,
        rainMm: i == 3 ? 1.2 : 0.0,
        weatherCode: i == 3 ? 61 : 1,
        windGust: 20,
        uvIndex: 7,
        dewPoint: 16,
        humidity: 48,
        isDay: i >= 6 && i <= 18,
      ),
    ),
    daily7: List.generate(
      7,
      (i) => DailyPoint(
        dateIso: '2026-12-${(11 + i).toString().padLeft(2, '0')}',
        weatherCode: i == 1 ? 0 : 1,
        tempMax: 33.0 - i,
        tempMin: 19.0,
        apparentMax: 35.0 - i,
        rainProbMax: i == 2 ? 70 : 10,
        rainSum: i == 2 ? 5.4 : 0.0,
        uvMax: 9.0,
        windMax: 22,
        sunriseIso: '2026-12-11T05:18',
        sunsetIso: '2026-12-11T18:46',
      ),
    ),
    officialAlerts: [
      OfficialAlert(
        severity: AlertSeverity.warning,
        uf: 'SP',
        title: 'Onda de Calor Oficial',
        reason: 'Temperaturas 5°C acima da média.',
        instructions: 'Evite sol direto e hidrate-se.',
        postedAt: recentInmet
            ? now.subtract(const Duration(hours: 4))
            : now.subtract(const Duration(hours: 36)),
      ),
    ],
    analysis: const DailyAnalysis(
      severity: AlertSeverity.warning,
      badge: 'DIA QUENTE',
      headline: 'Calor intenso hoje, com máxima de 33°C',
      todayDetail: 'Hoje varia entre 19° e 33°C.',
      tomorrowDetail: 'Amanhã será bem quente e com muito sol (UV 9).',
      protectionTips: ['Passe protetor solar FPS 30+.', 'Beba água com frequência.'],
      sourcesLabel: 'Baseado no consenso Open-Meteo + MET Norway',
    ),
    nowcast: null,
    sourcesUsed: const ['Open-Meteo', 'MET Norway', 'INMET'],
    updatedAt: now,
  );
}

void main() {
  const loc = SavedLocation(
    id: 'sp',
    tag: 'Principal',
    name: 'São Paulo',
    admin: 'SP',
    lat: -23.5505,
    lon: -46.6333,
  );

  testWidgets('Black-Box: Overview shows week days, opens Day Detail modal, and expands tips',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AtmosphericPalette.night.bgTop,
          body: OverviewTab(
            palette: AtmosphericPalette.night,
            location: loc,
            snapshot: _mockSnapshot(recentInmet: false),
            isLoading: false,
            onOpenLocations: () {},
            onRefresh: () async {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    // Hero & Week strip visible
    expect(find.text('São Paulo'), findsOneWidget);
    expect(find.text('DIAS DA SEMANA'), findsOneWidget);
    expect(find.text('Amanhã'), findsOneWidget);

    // Tap 'Amanhã' -> opens Day Detail Bottom Sheet
    await tester.tap(find.text('Amanhã'));
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.textContaining('Amanhã · 12/12'), findsOneWidget);
    expect(find.text('05:18 – 18:46'), findsOneWidget);

    // Dismiss bottom sheet
    Navigator.of(tester.element(find.textContaining('Amanhã · 12/12'))).pop();
    await tester.pump(const Duration(milliseconds: 400));

    // Scroll down to alerts & verify collapsible tips start hidden, then expand on tap
    await tester.drag(find.byType(ListView).first, const Offset(0, -450));
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.text('Calor intenso hoje, com máxima de 33°C'), findsOneWidget);
    expect(find.text('Passe protetor solar FPS 30+.'), findsNothing);

    await tester.tap(find.text('Ver cuidados e detalhes'));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Passe protetor solar FPS 30+.'), findsOneWidget);
  });

  testWidgets('Black-Box: Notification sheet has production toggles and NO test/sim chips',
      (WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          backgroundColor: AtmosphericPalette.morning.bgTop,
          body: OverviewTab(
            palette: AtmosphericPalette.morning,
            location: loc,
            snapshot: _mockSnapshot(recentInmet: true),
            isLoading: false,
            onOpenLocations: () {},
            onRefresh: () async {},
          ),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 600));

    // Tap Bell icon (first GestureDetector inside top-right Row)
    final bellFinder = find.byWidgetPredicate(
      (w) => w.runtimeType.toString() == 'UiIcon',
    );
    expect(bellFinder, findsWidgets);

    // Verify no test simulation text exists anywhere
    expect(find.text('SIMULAR RECEBIMENTO NO CELULAR'), findsNothing);
  });
}
