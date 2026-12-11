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
    required this.apparentMax,
    required this.rainProbMax,
    required this.rainSum,
    required this.uvMax,
    required this.windMax,
    required this.sunriseIso,
    required this.sunsetIso,
  });

  final String dateIso;
  final int weatherCode;
  final double tempMax;
  final double tempMin;
  final double apparentMax;
  final int rainProbMax;
  final double rainSum;
  final double uvMax;
  final double windMax;
  final String sunriseIso;
  final String sunsetIso;

  String get sunriseTime => sunriseIso.length >= 16 ? sunriseIso.substring(11, 16) : '--:--';
  String get sunsetTime => sunsetIso.length >= 16 ? sunsetIso.substring(11, 16) : '--:--';
}

enum AlertSeverity { safe, attention, warning, severe }

class RainNowcast {
  const RainNowcast({
    required this.minutesAway,
    required this.intensityLabel,
    required this.precipitationMm,
    required this.isStorm,
    required this.severity,
  });

  /// 0 means raining right now; 15, 30, 45, 60 means expected arrival in minutes.
  final int minutesAway;
  final String intensityLabel;
  final double precipitationMm;
  final bool isStorm;
  final AlertSeverity severity;

  String get etaLabel =>
      minutesAway <= 0 ? 'agora' : 'em ~$minutesAway min';
}

class OfficialAlert {
  const OfficialAlert({
    required this.severity,
    required this.uf,
    required this.title,
    required this.reason,
    required this.instructions,
    this.postedAt,
  });

  final AlertSeverity severity;
  final String uf;
  final String title;
  final String reason;
  final String instructions;
  final DateTime? postedAt;

  /// True only if the official INMET alert was posted within the last 24 hours.
  bool get isRecent {
    if (postedAt == null) return false;
    return DateTime.now().difference(postedAt!).inHours < 24;
  }
}

class DailyAnalysis {
  const DailyAnalysis({
    required this.severity,
    required this.badge,
    required this.headline,
    required this.todayDetail,
    required this.tomorrowDetail,
    required this.protectionTips,
    required this.sourcesLabel,
  });

  final AlertSeverity severity;
  final String badge;
  final String headline;
  final String todayDetail;
  final String tomorrowDetail;
  final List<String> protectionTips;
  final String sourcesLabel;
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
    required this.sunriseIso,
    required this.sunsetIso,
    required this.hourly24,
    required this.daily7,
    required this.officialAlerts,
    required this.analysis,
    required this.nowcast,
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
  final String sunriseIso;
  final String sunsetIso;
  final List<HourlyPoint> hourly24;
  final List<DailyPoint> daily7;
  final List<OfficialAlert> officialAlerts;
  final DailyAnalysis analysis;
  final RainNowcast? nowcast;
  final List<String> sourcesUsed;
  final DateTime updatedAt;

  String get sunriseTime => sunriseIso.length >= 16 ? sunriseIso.substring(11, 16) : '--:--';
  String get sunsetTime => sunsetIso.length >= 16 ? sunsetIso.substring(11, 16) : '--:--';
}
