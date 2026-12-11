import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/weather_models.dart';

class AppNotificationItem {
  const AppNotificationItem({
    required this.id,
    required this.categoryLabel,
    required this.title,
    required this.body,
    required this.severity,
    required this.weatherCode,
    required this.isDay,
    required this.timestamp,
  });

  final int id;
  final String categoryLabel;
  final String title;
  final String body;
  final AlertSeverity severity;
  final int weatherCode;
  final bool isDay;
  final DateTime timestamp;
}

class NotificationPrefs {
  const NotificationPrefs({
    this.rainEnabled = true,
    this.heatEnabled = true,
    this.officialEnabled = true,
  });

  final bool rainEnabled;
  final bool heatEnabled;
  final bool officialEnabled;

  NotificationPrefs copyWith({
    bool? rainEnabled,
    bool? heatEnabled,
    bool? officialEnabled,
  }) =>
      NotificationPrefs(
        rainEnabled: rainEnabled ?? this.rainEnabled,
        heatEnabled: heatEnabled ?? this.heatEnabled,
        officialEnabled: officialEnabled ?? this.officialEnabled,
      );
}

class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  static const _kRain = 'notif_rain_v1';
  static const _kHeat = 'notif_heat_v1';
  static const _kOfficial = 'notif_official_v1';

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final ValueNotifier<AppNotificationItem?> activeBanner = ValueNotifier(null);
  final ValueNotifier<NotificationPrefs> prefs = ValueNotifier(const NotificationPrefs());

  final Map<String, DateTime> _cooldowns = {};
  bool _initialized = false;
  int _nextId = 100;

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    try {
      final sp = await SharedPreferences.getInstance();
      prefs.value = NotificationPrefs(
        rainEnabled: sp.getBool(_kRain) ?? true,
        heatEnabled: sp.getBool(_kHeat) ?? true,
        officialEnabled: sp.getBool(_kOfficial) ?? true,
      );
    } catch (_) {}

    if (!kIsWeb) {
      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings();
      const settings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
      );
      try {
        await _plugin.initialize(settings: settings);
        final androidPlugin =
            _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
        await androidPlugin?.requestNotificationsPermission();
      } catch (_) {}
    }
  }

  Future<void> updatePrefs(NotificationPrefs next) async {
    prefs.value = next;
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setBool(_kRain, next.rainEnabled);
      await sp.setBool(_kHeat, next.heatEnabled);
      await sp.setBool(_kOfficial, next.officialEnabled);
    } catch (_) {}
  }

  void dismissBanner() {
    activeBanner.value = null;
  }

  /// Evaluates real live weather and fires brief, clear notifications if warranted
  /// (respecting a 2-hour cooldown per alert key unless [force] is true).
  Future<bool> evaluateAndNotify({
    required SavedLocation location,
    required WeatherSnapshot snapshot,
    bool force = false,
  }) async {
    final p = prefs.value;

    // 1. Official INMET alert if recent (< 24h)
    if (p.officialEnabled && snapshot.officialAlerts.any((a) => a.isRecent)) {
      final official = snapshot.officialAlerts.firstWhere((a) => a.isRecent);
      final key = 'official_${location.id}_${official.title}';
      if (force || _canFire(key)) {
        await _dispatch(
          key: key,
          categoryLabel: 'INMET · ${official.uf}',
          title: official.title,
          body: 'Aviso oficial em ${location.name}. Abra o app para ver os cuidados.',
          severity: official.severity,
          weatherCode: snapshot.weatherCode,
          isDay: snapshot.isDay,
        );
        return true;
      }
    }

    // 2. High-precision 15-minute Rain Nowcast (next 0..75 minutes)
    if (p.rainEnabled && snapshot.nowcast != null) {
      final nc = snapshot.nowcast!;
      final key = 'nowcast_${nc.severity.name}_${location.id}';
      if (force || _canFire(key)) {
        final advice = nc.severity == AlertSeverity.severe
            ? 'Evite áreas abertas e alagamentos.'
            : 'Vale levar guarda-chuva.';
        await _dispatch(
          key: key,
          categoryLabel: nc.intensityLabel,
          title: '${nc.intensityLabel} ${nc.etaLabel} · ${location.name}',
          body: 'Intensidade estimada ~${nc.precipitationMm.toStringAsFixed(1)} mm/h. $advice',
          severity: nc.severity,
          weatherCode: nc.isStorm ? 95 : 63,
          isDay: snapshot.isDay,
        );
        return true;
      }
    }

    // 2b. Fallback hourly rain check (next 4 hours)
    if (p.rainEnabled && snapshot.hourly24.isNotEmpty) {
      final next4 = snapshot.hourly24.take(4).toList();
      final storm = next4.where((h) => h.weatherCode >= 95).firstOrNull;
      final heavy = next4.where((h) => h.rainMm >= 6.0).firstOrNull;
      final moderate = next4.where((h) => h.rainMm >= 2.0 || h.rainProb >= 70).firstOrNull;
      final light = next4.where((h) => h.rainMm >= 0.4 || h.rainProb >= 45).firstOrNull;

      if (storm != null || heavy != null) {
        final slot = storm ?? heavy!;
        final key = 'rain_heavy_${location.id}';
        if (force || _canFire(key)) {
          await _dispatch(
            key: key,
            categoryLabel: 'Chuva forte',
            title: 'Chuva forte chegando · ${slot.hourLabel}',
            body:
                '${location.name}: intensidade forte (~${slot.rainMm.toStringAsFixed(0)} mm/h). Evite áreas abertas.',
            severity: AlertSeverity.severe,
            weatherCode: 95,
            isDay: slot.isDay,
          );
          return true;
        }
      } else if (moderate != null) {
        final key = 'rain_mod_${location.id}';
        if (force || _canFire(key)) {
          await _dispatch(
            key: key,
            categoryLabel: 'Chuva moderada',
            title: 'Chuva moderada prevista · ${moderate.hourLabel}',
            body: '${location.name}: ${moderate.rainProb}% de chance. Leve guarda-chuva.',
            severity: AlertSeverity.warning,
            weatherCode: 63,
            isDay: moderate.isDay,
          );
          return true;
        }
      } else if (light != null) {
        final key = 'rain_light_${location.id}';
        if (force || _canFire(key)) {
          await _dispatch(
            key: key,
            categoryLabel: 'Chuva leve',
            title: 'Chuva leve em ${location.name} · ${light.hourLabel}',
            body: 'Chance de ${light.rainProb}% nas próximas horas. Vale levar guarda-chuva.',
            severity: AlertSeverity.attention,
            weatherCode: 53,
            isDay: light.isDay,
          );
          return true;
        }
      }
    }

    // 3. Heat & High UV alerts
    if (p.heatEnabled && snapshot.daily7.isNotEmpty) {
      final today = snapshot.daily7.first;
      if (today.apparentMax >= 36 || today.tempMax >= 35) {
        final key = 'heat_extreme_${location.id}';
        if (force || _canFire(key)) {
          await _dispatch(
            key: key,
            categoryLabel: 'Calor extremo',
            title: 'Calor muito forte hoje · até ${today.tempMax.round()}°C',
            body: 'Sensação de ${today.apparentMax.round()}°C em ${location.name}. Beba água e evite sol direto.',
            severity: AlertSeverity.severe,
            weatherCode: 0,
            isDay: true,
          );
          return true;
        }
      } else if (today.apparentMax >= 31 || today.tempMax >= 30) {
        final key = 'heat_high_${location.id}';
        if (force || _canFire(key)) {
          await _dispatch(
            key: key,
            categoryLabel: 'Calor forte',
            title: 'Dia quente em ${location.name} · até ${today.tempMax.round()}°C',
            body: 'Sensação de até ${today.apparentMax.round()}°C. Hidrate-se e use protetor solar.',
            severity: AlertSeverity.warning,
            weatherCode: 0,
            isDay: true,
          );
          return true;
        }
      }
    }

    if (force) {
      await _dispatch(
        key: 'clear_${DateTime.now().millisecondsSinceEpoch}',
        categoryLabel: 'Tudo tranquilo',
        title: 'Tempo estável em ${location.name}',
        body: 'Sem chuva forte ou calor extremo previsto nas próximas horas.',
        severity: AlertSeverity.safe,
        weatherCode: snapshot.weatherCode,
        isDay: snapshot.isDay,
      );
      return true;
    }

    return false;
  }

  bool _canFire(String key) {
    final last = _cooldowns[key];
    if (last == null) return true;
    return DateTime.now().difference(last) >= const Duration(hours: 2);
  }

  Future<void> _dispatch({
    required String key,
    required String categoryLabel,
    required String title,
    required String body,
    required AlertSeverity severity,
    required int weatherCode,
    required bool isDay,
  }) async {
    _cooldowns[key] = DateTime.now();
    final id = _nextId++;

    // 1. Show realistic in-app phone heads-up banner (works on Web + Mobile)
    activeBanner.value = AppNotificationItem(
      id: id,
      categoryLabel: categoryLabel,
      title: title,
      body: body,
      severity: severity,
      weatherCode: weatherCode,
      isDay: isDay,
      timestamp: DateTime.now(),
    );

    // 2. Also fire real native Android / iOS system notification when on mobile
    if (!kIsWeb) {
      const androidDetails = AndroidNotificationDetails(
        'weather_clear_alerts',
        'Alertas Weather Clear',
        channelDescription: 'Avisos breves de chuva, intensidade e calor forte',
        importance: Importance.max,
        priority: Priority.high,
        playSound: true,
        enableVibration: true,
      );
      const details = NotificationDetails(
        android: androidDetails,
        iOS: DarwinNotificationDetails(presentAlert: true, presentSound: true),
      );
      try {
        await _plugin.show(
          id: id,
          title: title,
          body: body,
          notificationDetails: details,
        );
      } catch (_) {}
    }
  }
}
