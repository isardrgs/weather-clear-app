import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import '../models/weather_models.dart';
import 'weather_service.dart';

class LocationService {
  static final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 7),
      receiveTimeout: const Duration(seconds: 7),
    ),
  );

  /// Requests permission and returns the user's current GPS SavedLocation
  /// with exact neighborhood (bairro), city, and Brazilian UF when available.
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
            accuracy: LocationAccuracy.medium,
            timeLimit: Duration(seconds: 10),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }

      if (pos == null) return null;

      final place = await _reverseGeocode(pos.latitude, pos.longitude);
      return SavedLocation(
        id: 'gps',
        tag: 'Sua localização',
        name: place.primaryLabel,
        admin: place.secondaryLabel,
        lat: pos.latitude,
        lon: pos.longitude,
      );
    } catch (_) {
      return null;
    }
  }

  static Future<({String primaryLabel, String secondaryLabel})> _reverseGeocode(
    double lat,
    double lon,
  ) async {
    // 1. Primary: Nominatim (returns exact Brazilian neighborhood: suburb / neighbourhood)
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://nominatim.openstreetmap.org/reverse',
        queryParameters: {
          'format': 'jsonv2',
          'lat': lat.toStringAsFixed(5),
          'lon': lon.toStringAsFixed(5),
          'zoom': 16,
          'addressdetails': 1,
          'accept-language': 'pt-BR',
        },
        options: Options(
          headers: const {'User-Agent': 'WeatherClearApp/1.3 (personal weather app)'},
        ),
      );
      final addr = res.data?['address'] as Map<String, dynamic>?;
      if (addr != null) {
        final bairro = _firstNonEmpty([
          addr['suburb'],
          addr['neighbourhood'],
          addr['quarter'],
          addr['city_district'],
        ]);
        final city = _firstNonEmpty([
          addr['city'],
          addr['town'],
          addr['municipality'],
          addr['village'],
        ]);
        final stateRaw = _firstNonEmpty([addr['state'], addr['region']]);
        final uf = WeatherService.extractBrazilianUf(stateRaw) ?? stateRaw;

        if (bairro.isNotEmpty && city.isNotEmpty) {
          final secondary = uf.isNotEmpty ? '$city, $uf' : city;
          return (primaryLabel: bairro, secondaryLabel: secondary);
        }
        if (city.isNotEmpty) {
          return (primaryLabel: city, secondaryLabel: uf);
        }
      }
    } catch (_) {
      // Fall through to BigDataCloud
    }

    // 2. Fallback: BigDataCloud (fast keyless reverse geocoder)
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.bigdatacloud.net/data/reverse-geocode-client',
        queryParameters: {
          'latitude': lat.toStringAsFixed(5),
          'longitude': lon.toStringAsFixed(5),
          'localityLanguage': 'pt',
        },
      );
      final data = res.data;
      if (data != null) {
        final locality = (data['locality'] as String?)?.trim() ?? '';
        final city = (data['city'] as String?)?.trim() ?? '';
        final stateRaw = (data['principalSubdivision'] as String?)?.trim() ?? '';
        final uf = WeatherService.extractBrazilianUf(stateRaw) ?? stateRaw;

        if (locality.isNotEmpty && city.isNotEmpty && locality.toLowerCase() != city.toLowerCase()) {
          final secondary = uf.isNotEmpty ? '$city, $uf' : city;
          return (primaryLabel: locality, secondaryLabel: secondary);
        }
        final mainName = city.isNotEmpty ? city : (locality.isNotEmpty ? locality : 'Minha Localização');
        return (primaryLabel: mainName, secondaryLabel: uf);
      }
    } catch (_) {}

    return (primaryLabel: 'Minha Localização', secondaryLabel: '');
  }

  static String _firstNonEmpty(List<dynamic> candidates) {
    for (final c in candidates) {
      final s = c?.toString().trim() ?? '';
      if (s.isNotEmpty) return s;
    }
    return '';
  }
}
