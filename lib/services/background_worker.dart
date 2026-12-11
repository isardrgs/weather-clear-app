import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:workmanager/workmanager.dart';
import '../models/weather_models.dart';
import 'notification_service.dart';
import 'weather_service.dart';
import 'widget_sync_service.dart';

const String kWeatherPeriodicTask = 'weather_clear_15min_check';

@pragma('vm:entry-point')
void weatherCallbackDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await NotificationService.instance.init();
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString('aerea_locations_v1');

      SavedLocation target = const SavedLocation(
        id: 'sp',
        tag: 'Principal',
        name: 'São Paulo',
        admin: 'SP',
        lat: -23.5505,
        lon: -46.6333,
      );

      if (raw != null) {
        final list = (jsonDecode(raw) as List)
            .map((e) => SavedLocation.fromJson(e as Map<String, dynamic>))
            .toList();
        if (list.isNotEmpty) target = list.first;
      }

      final service = WeatherService();
      final snap = await service.fetchWeather(target);
      await WidgetSyncService.sync(target, snap);
      await NotificationService.instance.evaluateAndNotify(
        location: target,
        snapshot: snap,
      );
      return true;
    } catch (_) {
      return false;
    }
  });
}

class BackgroundWorker {
  static Future<void> register15MinSync() async {
    if (kIsWeb) return;
    try {
      await Workmanager().initialize(weatherCallbackDispatcher);
      await Workmanager().registerPeriodicTask(
        kWeatherPeriodicTask,
        kWeatherPeriodicTask,
        frequency: const Duration(minutes: 15),
        constraints: Constraints(networkType: NetworkType.connected),
        existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
      );
    } catch (_) {
      // Ignore on unsupported desktop targets
    }
  }
}
