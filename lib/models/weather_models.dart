class SavedLocation {
  const SavedLocation({
    required this.id,
    required this.tag,
    required this.name,
    required this.admin,
    required this.lat,
    required this.lon,
  });

  final String id;
  final String tag;
  final String name;
  final String admin;
  final double lat;
  final double lon;

  String get displayName => admin.isNotEmpty ? '$name, $admin' : name;

  Map<String, dynamic> toJson() => {
        'id': id,
        'tag': tag,
        'name': name,
        'admin': admin,
        'lat': lat,
        'lon': lon,
      };

  factory SavedLocation.fromJson(Map<String, dynamic> json) => SavedLocation(
        id: json['id'] as String,
        tag: (json['tag'] as String?) ?? 'Monitorado',
        name: json['name'] as String,
        admin: (json['admin'] as String?) ?? '',
        lat: (json['lat'] as num).toDouble(),
        lon: (json['lon'] as num).toDouble(),
      );
}

class HourlyPoint {
  const HourlyPoint({
    required this.timeIso,
    required this.hourLabel,
    required this.temp,
    required this.apparentTemp,
    required this.rainProb,
    required this.rainMm,
    required this.weatherCode,
    required this.windGust,
    required this.uvIndex,
    required this.dewPoint,
    required this.humidity,
    required this.isDay,
  });

  final String timeIso;
  final String hourLabel;
  final double temp;
  final double apparentTemp;
  final int rainProb;
  final double rainMm;
  final int weatherCode;
  final double windGust;
  final double uvIndex;
  final double dewPoint;
  final int humidity;
  final bool isDay;
}

class DailyPoint {
  const DailyPoint({
    required this.dateIso,
    required this.weatherCode,
    required this.tempMax,
    required this.tempMin,
    required this.rainProbMax,
    required this.rainSum,
    required this.uvMax,
  });

  final String dateIso;
  final int weatherCode;
  final double tempMax;
  final double tempMin;
  final int rainProbMax;
  final double rainSum;
  final double uvMax;
}

enum AlertSeverity { safe, attention, warning, severe }

enum AlertKind { rain, heat, uv, dryness, wind, cold, tempShift, official, safe }

class SmartAlert {
  const SmartAlert({
    required this.severity,
    required this.kind,
    required this.tag,
    required this.shortBadge,
    required this.title,
    required this.description,
    this.source,
  });

  final AlertSeverity severity;
  final AlertKind kind;
  final String tag;
  final String shortBadge;
  final String title;
  final String description;
  final String? source;
}

class WeatherSnapshot {
  const WeatherSnapshot({
    required this.temp,
    required this.apparentTemp,
    required this.humidity,
    required this.isDay,
    required this.precipitation,
    required this.weatherCode,
    required this.pressure,
    required this.windSpeed,
    required this.windDirection,
    required this.windGusts,
    required this.uvIndex,
    required this.dewPoint,
    required this.hourly24,
    required this.daily10,
    required this.alerts,
    required this.dailySummary,
    required this.sourcesUsed,
    required this.updatedAt,
  });

  final double temp;
  final double apparentTemp;
  final int humidity;
  final bool isDay;
  final double precipitation;
  final int weatherCode;
  final double pressure;
  final double windSpeed;
  final int windDirection;
  final double windGusts;
  final double uvIndex;
  final double dewPoint;
  final List<HourlyPoint> hourly24;
  final List<DailyPoint> daily10;
  final List<SmartAlert> alerts;
  final String dailySummary;
  final List<String> sourcesUsed;
  final DateTime updatedAt;
}
