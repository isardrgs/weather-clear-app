import 'dart:math' as math;
import 'package:dio/dio.dart';
import '../models/weather_models.dart';

class WeatherService {
  WeatherService()
      : _dio = Dio(
          BaseOptions(
            connectTimeout: const Duration(seconds: 10),
            receiveTimeout: const Duration(seconds: 10),
          ),
        );

  final Dio _dio;

  Future<WeatherSnapshot> fetchWeather(SavedLocation location) async {
    // 1. Primary source: Open-Meteo (fast, keyless, rich hourly/daily)
    final openMeteoFuture = _dio.get<Map<String, dynamic>>(
      'https://api.open-meteo.com/v1/forecast',
      queryParameters: {
        'latitude': location.lat.toStringAsFixed(4),
        'longitude': location.lon.toStringAsFixed(4),
        'current':
            'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,surface_pressure,wind_speed_10m,wind_direction_10m,wind_gusts_10m',
        'hourly':
            'temperature_2m,apparent_temperature,relative_humidity_2m,precipitation_probability,precipitation,weather_code,wind_gusts_10m,uv_index,dew_point_2m,is_day',
        'daily':
            'weather_code,temperature_2m_max,temperature_2m_min,precipitation_sum,precipitation_probability_max,uv_index_max',
        'forecast_days': 10,
        'timezone': 'auto',
      },
    );

    // 2. Secondary consensus source: MET Norway (ECMWF official, keyless)
    final metNorwayFuture = _fetchMetNorwayConsensus(location.lat, location.lon);

    // 3. Official Brazilian alerts: INMET public JSON mirror (by state UF)
    final uf = _extractBrazilianUf(location.admin);
    final inmetFuture = uf != null ? _fetchInmetAlerts(uf) : Future.value(<SmartAlert>[]);

    final results = await Future.wait([openMeteoFuture, metNorwayFuture, inmetFuture]);
    final res = results[0] as Response<Map<String, dynamic>>;
    final metConsensus = results[1] as _MetNorwayCheck?;
    final inmetAlerts = results[2] as List<SmartAlert>;

    final sources = <String>['Open-Meteo'];
    if (metConsensus != null) sources.add('MET Norway');
    if (inmetAlerts.isNotEmpty) sources.add('INMET');

    final data = res.data!;
    final cur = data['current'] as Map<String, dynamic>;
    final hourly = data['hourly'] as Map<String, dynamic>;
    final daily = data['daily'] as Map<String, dynamic>;

    final hTimes = (hourly['time'] as List).cast<String>();
    final nowKey = DateTime.now().toIso8601String().substring(0, 13);
    int startIdx = hTimes.indexWhere((t) => t.substring(0, 13).compareTo(nowKey) >= 0);
    if (startIdx < 0) startIdx = 0;

    final hourly24 = <HourlyPoint>[];
    for (int i = startIdx; i < (startIdx + 24).clamp(0, hTimes.length); i++) {
      final isNow = i == startIdx;
      hourly24.add(
        HourlyPoint(
          timeIso: hTimes[i],
          hourLabel: isNow ? 'Agora' : hTimes[i].substring(11, 16),
          temp: (hourly['temperature_2m'][i] as num).toDouble(),
          apparentTemp: ((hourly['apparent_temperature'][i] as num?) ?? (hourly['temperature_2m'][i] as num)).toDouble(),
          humidity: ((hourly['relative_humidity_2m'][i] as num?) ?? 50).round(),
          rainProb: ((hourly['precipitation_probability'][i] as num?) ?? 0).round(),
          rainMm: ((hourly['precipitation'][i] as num?) ?? 0).toDouble(),
          weatherCode: ((hourly['weather_code'][i] as num?) ?? 0).round(),
          windGust: ((hourly['wind_gusts_10m'][i] as num?) ?? 0).toDouble(),
          uvIndex: ((hourly['uv_index'][i] as num?) ?? 0).toDouble(),
          dewPoint: ((hourly['dew_point_2m'][i] as num?) ?? 0).toDouble(),
          isDay: ((hourly['is_day'][i] as num?) ?? 1) == 1,
        ),
      );
    }

    final dTimes = (daily['time'] as List).cast<String>();
    final daily10 = <DailyPoint>[];
    for (int i = 0; i < dTimes.length; i++) {
      daily10.add(
        DailyPoint(
          dateIso: dTimes[i],
          weatherCode: ((daily['weather_code'][i] as num?) ?? 0).round(),
          tempMax: (daily['temperature_2m_max'][i] as num).toDouble(),
          tempMin: (daily['temperature_2m_min'][i] as num).toDouble(),
          rainProbMax: ((daily['precipitation_probability_max'][i] as num?) ?? 0).round(),
          rainSum: ((daily['precipitation_sum'][i] as num?) ?? 0).toDouble(),
          uvMax: ((daily['uv_index_max'][i] as num?) ?? 0).toDouble(),
        ),
      );
    }

    final currentTemp = (cur['temperature_2m'] as num).toDouble();
    final apparentTemp = (cur['apparent_temperature'] as num).toDouble();
    final humidity = ((cur['relative_humidity_2m'] as num?) ?? 50).round();
    final windGusts = ((cur['wind_gusts_10m'] as num?) ?? 0).toDouble();

    final alerts = _buildSmartAlerts(
      currentTemp: currentTemp,
      apparentTemp: apparentTemp,
      humidity: humidity,
      currentGust: windGusts,
      next24: hourly24,
      today: daily10.isNotEmpty ? daily10.first : null,
      metConsensus: metConsensus,
      officialAlerts: inmetAlerts,
    );

    final summary = _buildPlainSummary(
      temp: currentTemp,
      apparent: apparentTemp,
      humidity: humidity,
      next24: hourly24,
    );

    return WeatherSnapshot(
      temp: currentTemp,
      apparentTemp: apparentTemp,
      humidity: humidity,
      isDay: ((cur['is_day'] as num?) ?? 1) == 1,
      precipitation: ((cur['precipitation'] as num?) ?? 0).toDouble(),
      weatherCode: ((cur['weather_code'] as num?) ?? 0).round(),
      pressure: ((cur['surface_pressure'] as num?) ?? 1013).toDouble(),
      windSpeed: ((cur['wind_speed_10m'] as num?) ?? 0).toDouble(),
      windDirection: ((cur['wind_direction_10m'] as num?) ?? 0).round(),
      windGusts: windGusts,
      uvIndex: hourly24.isNotEmpty ? hourly24.first.uvIndex : 0,
      dewPoint: hourly24.isNotEmpty ? hourly24.first.dewPoint : 0,
      hourly24: hourly24,
      daily10: daily10,
      alerts: alerts,
      dailySummary: summary,
      sourcesUsed: sources,
      updatedAt: DateTime.now(),
    );
  }

  /// Cross-checks Open-Meteo against MET Norway (official ECMWF model, free & keyless).
  Future<_MetNorwayCheck?> _fetchMetNorwayConsensus(double lat, double lon) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>(
        'https://api.met.no/weatherapi/locationforecast/2.0/compact',
        queryParameters: {
          'lat': lat.toStringAsFixed(3),
          'lon': lon.toStringAsFixed(3),
        },
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      final series = (res.data?['properties']?['timeseries'] as List?) ?? [];
      if (series.isEmpty) return null;

      double rainNext6h = 0;
      double maxTemp6h = -99;
      for (final entry in series.take(6)) {
        final data = entry['data'] as Map<String, dynamic>?;
        final instant = data?['instant']?['details'] as Map<String, dynamic>?;
        final next1h = data?['next_1_hours']?['details'] as Map<String, dynamic>?;
        final t = (instant?['air_temperature'] as num?)?.toDouble();
        if (t != null && t > maxTemp6h) maxTemp6h = t;
        rainNext6h += (next1h?['precipitation_amount'] as num?)?.toDouble() ?? 0;
      }
      return _MetNorwayCheck(rainNext6h: rainNext6h, maxTemp6h: maxTemp6h);
    } catch (_) {
      return null;
    }
  }

  /// Fetches active official INMET alerts for Brazilian states via public JSON API.
  Future<List<SmartAlert>> _fetchInmetAlerts(String uf) async {
    try {
      final res = await _dio.get<dynamic>(
        'https://radarmeteorologico.com.br/api/v1/alertas',
        queryParameters: {'uf': uf},
        options: Options(
          sendTimeout: const Duration(seconds: 5),
          receiveTimeout: const Duration(seconds: 5),
        ),
      );
      final raw = res.data;
      final list = raw is List
          ? raw
          : (raw is Map<String, dynamic> ? (raw['alertas'] as List? ?? raw['data'] as List? ?? []) : []);

      final alerts = <SmartAlert>[];
      final seenTitles = <String>{};
      for (final item in list) {
        if (item is! Map) continue;
        final sevText = (item['severidade'] ?? item['nivel'] ?? '').toString().toLowerCase();
        final desc = (item['descricao'] ?? item['evento'] ?? 'Aviso oficial em vigor').toString().trim();
        final normKey = desc.toLowerCase();
        if (seenTitles.contains(normKey)) continue;
        seenTitles.add(normKey);

        final instructions = (item['instrucoes'] ?? item['riscos'] ?? '').toString().trim();
        final severity = sevText.contains('grande') || sevText.contains('vermelho')
            ? AlertSeverity.severe
            : sevText.contains('perigo') || sevText.contains('laranja')
                ? AlertSeverity.warning
                : AlertSeverity.attention;

        alerts.add(SmartAlert(
          severity: severity,
          kind: AlertKind.official,
          tag: 'INMET · $uf',
          shortBadge: 'OFICIAL',
          title: desc,
          description: instructions.isNotEmpty
              ? instructions
              : 'Boletim oficial ativo para o estado ($uf).',
          source: 'INMET',
        ));
        if (alerts.length >= 1) break; // Never flood with duplicate state bulletins
      }
      return alerts;
    } catch (_) {
      return [];
    }
  }

  List<SmartAlert> _buildSmartAlerts({
    required double currentTemp,
    required double apparentTemp,
    required int humidity,
    required double currentGust,
    required List<HourlyPoint> next24,
    required DailyPoint? today,
    required _MetNorwayCheck? metConsensus,
    required List<SmartAlert> officialAlerts,
  }) {
    final alerts = <SmartAlert>[...officialAlerts];
    if (next24.isEmpty) return alerts;

    final next4 = next24.take(4).toList();
    final next12 = next24.take(12).toList();

    // 1. RAIN & STORM (with Multi-API confirmation when MET Norway is available)
    final storm = next4.where((s) => const [95, 96, 99].contains(s.weatherCode)).firstOrNull;
    final heavy = next4.where((s) => s.rainMm >= 3.0 || s.rainProb >= 75).firstOrNull;
    final light = next4.where((s) => s.rainMm >= 0.4 || s.rainProb >= 45).firstOrNull;
    final metConfirmsRain = metConsensus != null && metConsensus.rainNext6h >= 0.5;
    final rainSource = metConfirmsRain ? 'Confirmado: Open-Meteo + MET Norway' : 'Open-Meteo';

    if (storm != null) {
      alerts.add(SmartAlert(
        severity: AlertSeverity.severe,
        kind: AlertKind.rain,
        tag: 'Tempestade',
        shortBadge: storm.hourLabel,
        title: 'Chuva forte com raios perto das ${storm.hourLabel}',
        description:
            'Previsão de ${storm.rainMm.toStringAsFixed(1)} mm/h (${storm.rainProb}%). Evite áreas abertas.',
        source: rainSource,
      ));
    } else if (heavy != null) {
      alerts.add(SmartAlert(
        severity: AlertSeverity.warning,
        kind: AlertKind.rain,
        tag: 'Chuva Forte',
        shortBadge: heavy.hourLabel,
        title: 'Chuva moderada a forte prevista (${heavy.hourLabel})',
        description:
            'Estimativa de ${heavy.rainMm.toStringAsFixed(1)} mm (${heavy.rainProb}%). Leve guarda-chuva.',
        source: rainSource,
      ));
    } else if (light != null || metConfirmsRain) {
      final hh = light?.hourLabel ?? 'próx. 6h';
      alerts.add(SmartAlert(
        severity: AlertSeverity.attention,
        kind: AlertKind.rain,
        tag: 'Chuva Leve',
        shortBadge: hh,
        title: 'Pode chover fraco ($hh)',
        description: light != null
            ? 'Chance de ${light.rainProb}% (${light.rainMm.toStringAsFixed(1)} mm). Vale levar guarda-chuva.'
            : 'MET Norway indica chuva leve nas próximas 6h (${metConsensus!.rainNext6h.toStringAsFixed(1)} mm).',
        source: rainSource,
      ));
    }

    // 2. HEAT ALERTS (Extreme Heat / Strong Heat)
    final peakTemp = math.max(
      currentTemp,
      next12.map((e) => e.temp).reduce(math.max),
    );
    final peakFeels = math.max(
      apparentTemp,
      next12.map((e) => e.apparentTemp).reduce(math.max),
    );
    final metConfirmsHeat = metConsensus != null && metConsensus.maxTemp6h >= 31;
    final heatSource = metConfirmsHeat ? 'Confirmado: Open-Meteo + MET Norway' : 'Open-Meteo';

    if (peakFeels >= 38 || peakTemp >= 36) {
      alerts.add(SmartAlert(
        severity: AlertSeverity.severe,
        kind: AlertKind.heat,
        tag: 'Calor Extremo',
        shortBadge: '${peakFeels.round()}°',
        title: 'Calor muito forte — sensação de até ${peakFeels.round()}°C',
        description:
            'Beba bastante água, use roupas leves e evite sol direto nos horários mais quentes.',
        source: heatSource,
      ));
    } else if (peakFeels >= 32 || peakTemp >= 31) {
      alerts.add(SmartAlert(
        severity: AlertSeverity.warning,
        kind: AlertKind.heat,
        tag: 'Calor Intenso',
        shortBadge: '${peakFeels.round()}°',
        title: 'Dia quente com sensação de até ${peakFeels.round()}°C',
        description:
            'Hidrate-se com frequência e prefira sombra entre 11h e 16h.',
        source: heatSource,
      ));
    }

    // 3. UV INDEX ALERT (only if not already showing severe heat to avoid repetition)
    final peakUv = math.max(
      today?.uvMax ?? 0,
      next12.map((e) => e.uvIndex).reduce(math.max),
    );
    if (peakUv >= 8 && !alerts.any((a) => a.kind == AlertKind.heat)) {
      alerts.add(SmartAlert(
        severity: AlertSeverity.warning,
        kind: AlertKind.uv,
        tag: 'Sol Muito Forte',
        shortBadge: 'UV ${peakUv.round()}',
        title: 'Radiação solar muito alta hoje (UV ${peakUv.round()})',
        description: 'Use protetor solar, óculos escuros e boné entre 10h e 15h.',
        source: 'Open-Meteo',
      ));
    } else if (peakUv >= 6 && !alerts.any((a) => a.kind == AlertKind.heat)) {
      alerts.add(SmartAlert(
        severity: AlertSeverity.attention,
        kind: AlertKind.uv,
        tag: 'Sol Forte',
        shortBadge: 'UV ${peakUv.round()}',
        title: 'Índice UV alto ao longo do dia',
        description: 'Recomendado usar protetor solar ao sair sob sol direto.',
        source: 'Open-Meteo',
      ));
    }

    // 4. LOW HUMIDITY / DRY AIR ALERT
    final minHumidity = math.min(
      humidity,
      next12.map((e) => e.humidity).reduce(math.min),
    );
    if (minHumidity <= 25) {
      alerts.add(SmartAlert(
        severity: AlertSeverity.warning,
        kind: AlertKind.dryness,
        tag: 'Ar Muito Seco',
        shortBadge: '$minHumidity%',
        title: 'Umidade baixa de até $minHumidity%',
        description: 'Beba água mesmo sem sede e evite exercícios intensos ao sol.',
        source: 'Open-Meteo',
      ));
    }

    // 5. COLD / SUDDEN TEMPERATURE DROP
    final minFeels = next12.map((e) => e.apparentTemp).reduce(math.min);
    if (minFeels <= 10) {
      alerts.add(SmartAlert(
        severity: AlertSeverity.attention,
        kind: AlertKind.cold,
        tag: 'Frio Forte',
        shortBadge: '${minFeels.round()}°',
        title: 'Sensação de frio de até ${minFeels.round()}°C',
        description: 'Separe um agasalho mais quente antes de sair.',
        source: 'Open-Meteo',
      ));
    }

    if (next24.length >= 7) {
      final delta = next24[6].temp - next24[0].temp;
      if (delta <= -5) {
        alerts.add(SmartAlert(
          severity: AlertSeverity.attention,
          kind: AlertKind.tempShift,
          tag: 'Virada no Tempo',
          shortBadge: '${delta.round()}°',
          title: 'Vai esfriar ${delta.abs().round()}°C nas próximas 6 horas',
          description:
              'Temperatura cai de ${next24[0].temp.round()}° para ${next24[6].temp.round()}°C. Leve uma blusa.',
          source: 'Open-Meteo',
        ));
      }
    }

    // 6. STRONG WIND GUSTS
    final maxGust = next4.fold<double>(currentGust, (prev, s) => s.windGust > prev ? s.windGust : prev);
    if (maxGust >= 45) {
      alerts.add(SmartAlert(
        severity: maxGust >= 65 ? AlertSeverity.warning : AlertSeverity.attention,
        kind: AlertKind.wind,
        tag: 'Vento Forte',
        shortBadge: '${maxGust.round()} km/h',
        title: 'Rajadas de até ${maxGust.round()} km/h',
        description: 'Atenção com objetos soltos e árvores ao caminhar.',
        source: 'Open-Meteo',
      ));
    }

    // Deduplicate by kind & keep at most 2 highest-priority unique advisories
    final uniqueByKind = <AlertKind, SmartAlert>{};
    for (final a in alerts) {
      final existing = uniqueByKind[a.kind];
      if (existing == null || a.severity.index > existing.severity.index) {
        uniqueByKind[a.kind] = a;
      }
    }
    final deduped = uniqueByKind.values.toList()
      ..sort((a, b) => b.severity.index.compareTo(a.severity.index));

    return deduped.take(2).toList();
  }

  String _buildPlainSummary({
    required double temp,
    required double apparent,
    required int humidity,
    required List<HourlyPoint> next24,
  }) {
    final rainSoon = next24.take(4).any((h) => h.rainProb >= 45 || h.rainMm >= 0.5);
    final tempWord = apparent >= 33
        ? 'Muito calor e abafamento'
        : apparent >= 27
            ? 'Tempo quente'
            : apparent <= 15
                ? 'Tempo frio'
                : 'Temperatura agradável';

    final rainPart = rainSoon
        ? 'com chance de chuva nas próximas horas.'
        : humidity <= 32
            ? 'com ar seco e sem chuva prevista.'
            : 'e sem chuva prevista por enquanto.';

    return '$tempWord, $rainPart';
  }

  Future<List<SavedLocation>> searchCities(String query) async {
    if (query.trim().length < 2) return [];
    final res = await _dio.get<Map<String, dynamic>>(
      'https://geocoding-api.open-meteo.com/v1/search',
      queryParameters: {
        'name': query.trim(),
        'count': 5,
        'language': 'pt',
        'format': 'json',
      },
    );
    final results = (res.data?['results'] as List?) ?? [];
    return results.map((item) {
      final map = item as Map<String, dynamic>;
      final admin = (map['admin1'] as String?) ?? (map['country_code'] as String?) ?? '';
      return SavedLocation(
        id: 'loc_${map['id']}',
        tag: 'Monitorado',
        name: map['name'] as String,
        admin: admin,
        lat: (map['latitude'] as num).toDouble(),
        lon: (map['longitude'] as num).toDouble(),
      );
    }).toList();
  }

  static String? _extractBrazilianUf(String admin) {
    final normalized = admin.trim().toLowerCase();
    const map = {
      'ac': 'AC', 'acre': 'AC',
      'al': 'AL', 'alagoas': 'AL',
      'ap': 'AP', 'amapá': 'AP', 'amapa': 'AP',
      'am': 'AM', 'amazonas': 'AM',
      'ba': 'BA', 'bahia': 'BA',
      'ce': 'CE', 'ceará': 'CE', 'ceara': 'CE',
      'df': 'DF', 'distrito federal': 'DF',
      'es': 'ES', 'espírito santo': 'ES', 'espirito santo': 'ES',
      'go': 'GO', 'goiás': 'GO', 'goias': 'GO',
      'ma': 'MA', 'maranhão': 'MA', 'maranhao': 'MA',
      'mt': 'MT', 'mato grosso': 'MT',
      'ms': 'MS', 'mato grosso do sul': 'MS',
      'mg': 'MG', 'minas gerais': 'MG',
      'pa': 'PA', 'pará': 'PA', 'para': 'PA',
      'pb': 'PB', 'paraíba': 'PB', 'paraiba': 'PB',
      'pr': 'PR', 'paraná': 'PR', 'parana': 'PR',
      'pe': 'PE', 'pernambuco': 'PE',
      'pi': 'PI', 'piauí': 'PI', 'piaui': 'PI',
      'rj': 'RJ', 'rio de janeiro': 'RJ',
      'rn': 'RN', 'rio grande do norte': 'RN',
      'rs': 'RS', 'rio grande do sul': 'RS',
      'ro': 'RO', 'rondônia': 'RO', 'rondonia': 'RO',
      'rr': 'RR', 'roraima': 'RR',
      'sc': 'SC', 'santa catarina': 'SC',
      'sp': 'SP', 'são paulo': 'SP', 'sao paulo': 'SP',
      'se': 'SE', 'sergipe': 'SE',
      'to': 'TO', 'tocantins': 'TO',
    };
    return map[normalized];
  }

  static String windDirLabel(int deg) {
    const dirs = ['Norte', 'Nordeste', 'Leste', 'Sudeste', 'Sul', 'Sudoeste', 'Oeste', 'Noroeste'];
    return dirs[((deg % 360) / 45).round() % 8];
  }

  static String uvLabel(double uv) {
    if (uv < 3) return 'UV Baixo';
    if (uv < 6) return 'UV Moderado';
    if (uv < 8) return 'UV Alto';
    if (uv < 11) return 'UV Muito alto';
    return 'UV Extremo';
  }

  static String wmoHeadline(int code, bool isDay) {
    if (code == 0) return isDay ? 'Céu aberto\ne limpo' : 'Noite de\ncéu aberto';
    if (code == 1 || code == 2) return isDay ? 'Sol entre\npoucas nuvens' : 'Noite com\npoucas nuvens';
    if (code == 3) return isDay ? 'Céu\nnublado' : 'Noite\nnublada';
    if (code == 45 || code == 48) return isDay ? 'Neblina\nna região' : 'Névoa\nnoturna';
    if (code >= 51 && code <= 57) return isDay ? 'Garoa\nleve' : 'Noite com\ngaroa';
    if ((code >= 61 && code <= 67) || (code >= 80 && code <= 82)) {
      return isDay ? 'Chuva\nna região' : 'Noite\nchuvosa';
    }
    if (code >= 95) return isDay ? 'Chuva forte\ne trovoadas' : 'Tempestade\nnoturna';
    return isDay ? 'Tempo\nestável' : 'Noite\nestável';
  }

  static String wmoShortLabel(int code) {
    if (code == 0) return 'Céu limpo';
    if (code == 1 || code == 2) return 'Poucas nuvens';
    if (code == 3) return 'Nublado';
    if (code == 45 || code == 48) return 'Neblina';
    if (code >= 51 && code <= 57) return 'Garoa';
    if ((code >= 61 && code <= 67) || (code >= 80 && code <= 82)) return 'Chuva';
    if (code >= 95) return 'Tempestade';
    return 'Estável';
  }
}

class _MetNorwayCheck {
  const _MetNorwayCheck({required this.rainNext6h, required this.maxTemp6h});
  final double rainNext6h;
  final double maxTemp6h;
}
