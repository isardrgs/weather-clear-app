import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import '../models/weather_models.dart';

class LocationService {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 6),
      receiveTimeout: const Duration(seconds: 6),
    ),
  );

  /// Requests permission and returns the user's current GPS SavedLocation,
  /// or null if denied/unavailable.
  static Future<SavedLocation?> detectCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) return null;

      LocationPermission perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        return null;
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.low,
            timeLimit: Duration(seconds: 8),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }

      if (pos == null) return null;

      final place = await _reverseGeocode(pos.latitude, pos.longitude);
      return SavedLocation(
        id: 'gps',
        tag: 'GPS',
        name: place.city,
        admin: place.admin,
        lat: pos.latitude,
        lon: pos.longitude,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<({String city, String admin})> _reverseGeocode(
    double lat,
    double lon,
  ) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.bigdatacloud.net/data/reverse-geocode-client',
        queryParameters: {
          'latitude': lat.toStringAsFixed(4),
          'longitude': lon.toStringAsFixed(4),
          'localityLanguage': 'pt',
        },
      );
      final data = res.data;
      if (data != null) {
        final city = (data['city'] as String?)?.trim();
        final locality = (data['locality'] as String?)?.trim();
        final admin = (data['principalSubdivision'] as String?)?.trim() ?? '';
        final resolvedCity = (city != null && city.isNotEmpty)
            ? city
            : (locality != null && locality.isNotEmpty ? locality : 'Minha Localização');
        return (city: resolvedCity, admin: admin);
      }
    } catch (_) {}
    return (city: 'Minha Localização', admin: '');
  }
}
