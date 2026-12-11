import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/weather_models.dart';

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
  static const _kCooldowns = 'notif_cooldowns_v1';
  static const _cooldownDuration = Duration(hours: 3);

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  final ValueNotifier<NotificationPrefs> prefs = ValueNotifier(const NotificationPrefs());

  final Map<String, int> _cooldownsMs = {};
  bool _initialized = false;
  int _nextId = 100;
  String? lastDispatchedTitle;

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
      final rawCooldowns = sp.getString(_kCooldowns);
      if (rawCooldowns != null) {
        final map = jsonDecode(rawCooldowns) as Map<String, dynamic>;
        map.forEach((k, v) {
          if (v is int) _cooldownsMs[k] = v;
        });
      }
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

  /// Evaluates live weather and sends at most ONE real system notification,
  /// respecting a persistent 3-hour cooldown saved in SharedPreferences.
  Future<bool> evaluateAndNotify({
    required SavedLocation location,
    required WeatherSnapshot snapshot,
    bool force = false,
  }) async {
    await init();
    final p = prefs.value;

    // 1. Official INMET alert only if recent (< 24h)
    if (p.officialEnabled && snapshot.officialAlerts.any((a) => a.isRecent)) {
      final official = snapshot.officialAlerts.firstWhere((a) => a.isRecent);
      final key = 'official_${location.id}_${official.title}';
      if (force || _canFire(key)) {
        await _dispatchSystemNotification(
          key: key,
          title: official.title,
          body: 'Aviso oficial INMET (${official.uf}) em ${location.name}.',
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
        await _dispatchSystemNotification(
          key: key,
          title: '${nc.intensityLabel} ${nc.etaLabel} · ${location.name}',
          body: 'Intensidade ~${nc.precipitationMm.toStringAsFixed(1)} mm/h. $advice',
        );
        return true;
      }
    }

    // 3. Fallback hourly rain check (next 4 hours)
    if (p.rainEnabled && snapshot.hourly24.isNotEmpty) {
      final next4 = snapshot.hourly24.take(4).toList();
      final storm = next4.where((h) => h.weatherCode >= 95).firstOrNull;
      final heavy = next4.where((h) => h.rainMm >= 6.0).firstOrNull;
      final moderate = next4.where((h) => h.rainMm >= 2.0 || h.rainProb >= 70).firstOrNull;

      if (storm != null || heavy != null) {
        final slot = storm ?? heavy!;
        final key = 'rain_heavy_${location.id}';
        if (force || _canFire(key)) {
          await _dispatchSystemNotification(
            key: key,
            title: 'Chuva forte chegando · ${slot.hourLabel}',
            body: '${location.name}: intensidade forte. Evite áreas abertas.',
          );
          return true;
        }
      } else if (moderate != null) {
        final key = 'rain_mod_${location.id}';
        if (force || _canFire(key)) {
          await _dispatchSystemNotification(
            key: key,
            title: 'Chuva moderada prevista · ${moderate.hourLabel}',
            body: '${location.name}: ${moderate.rainProb}% de chance. Leve guarda-chuva.',
          );
          return true;
        }
      }
    }

    // 4. Strong Heat alert
    if (p.heatEnabled && snapshot.daily7.isNotEmpty) {
      final today = snapshot.daily7.first;
      if (today.apparentMax >= 35 || today.tempMax >= 34) {
        final key = 'heat_${location.id}';
        if (force || _canFire(key)) {
          await _dispatchSystemNotification(
            key: key,
            title: 'Calor forte hoje em ${location.name} · até ${today.tempMax.round()}°C',
            body: 'Sensação de ${today.apparentMax.round()}°C. Beba água e evite sol direto.',
          );
          return true;
        }
      }
    }

    return false;
  }

  bool _canFire(String key) {
    final lastMs = _cooldownsMs[key];
    if (lastMs == null) return true;
    final elapsed = DateTime.now().millisecondsSinceEpoch - lastMs;
    return elapsed >= _cooldownDuration.inMilliseconds;
  }

  Future<void> _saveCooldowns() async {
    try {
      final sp = await SharedPreferences.getInstance();
      await sp.setString(_kCooldowns, jsonEncode(_cooldownsMs));
    } catch (_) {}
  }

  Future<void> _dispatchSystemNotification({
    required String key,
    required String title,
    required String body,
  }) async {
    _cooldownsMs[key] = DateTime.now().millisecondsSinceEpoch;
    lastDispatchedTitle = title;
    await _saveCooldowns();

    if (kIsWeb) return;

    const androidDetails = AndroidNotificationDetails(
      'weather_clear_alerts',
      'Alertas Weather Clear',
      channelDescription: 'Avisos breves de chuva, intensidade e calor forte',
      importance: Importance.high,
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
        id: _nextId++,
        title: title,
        body: body,
        notificationDetails: details,
      );
    } catch (_) {}
  }
}
