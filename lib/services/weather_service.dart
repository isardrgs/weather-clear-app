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
    // 1. Primary: Open-Meteo (ECMWF/GFS/ICON high-resolution blend, keyless)
    final openMeteoFuture = _dio.get<Map<String, dynamic>>(
      'https://api.open-meteo.com/v1/forecast',
      queryParameters: {
        'latitude': location.lat.toStringAsFixed(4),
        'longitude': location.lon.toStringAsFixed(4),
        'current':
            'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,surface_pressure,wind_speed_10m,wind_direction_10m,wind_gusts_10m',
        'hourly':
            'temperature_2m,apparent_temperature,relative_humidity_2m,precipitation_probability,precipitation,weather_code,wind_gusts_10m,uv_index,dew_point_2m,is_day',
        'minutely_15': 'precipitation,weather_code',
        'forecast_minutely_15': 8,
        'daily':
            'weather_code,temperature_2m_max,temperature_2m_min,apparent_temperature_max,precipitation_sum,precipitation_probability_max,uv_index_max,wind_speed_10m_max,sunrise,sunset',
        'forecast_days': 8,
        'timezone': 'auto',
      },
    );

    // 2. Secondary reliable consensus: MET Norway (official ECMWF)
    final metNorwayFuture = _fetchMetNorwayConsensus(location.lat, location.lon);

    // 3. Official Brazilian alerts: INMET public JSON endpoint (strictly user's state UF)
    final uf = extractBrazilianUf(location.admin);
    final inmetFuture = uf != null ? _fetchInmetAlerts(uf) : Future.value(<OfficialAlert>[]);

    final results = await Future.wait([openMeteoFuture, metNorwayFuture, inmetFuture]);
    final res = results[0] as Response<Map<String, dynamic>>;
    final metConsensus = results[1] as _MetNorwayCheck?;
    final officialAlerts = results[2] as List<OfficialAlert>;

    final sources = <String>['Open-Meteo'];
    if (metConsensus != null) sources.add('MET Norway');
    if (officialAlerts.isNotEmpty) sources.add('INMET');

    final data = res.data!;
    final cur = data['current'] as Map<String, dynamic>;
    final hourly = data['hourly'] as Map<String, dynamic>;
    final daily = data['daily'] as Map<String, dynamic>;

    final hTimes = (hourly['time'] as List).cast<String>();
    // Use API's own local current time so any timezone aligns accurately
    final curTimeIso = (cur['time'] as String?) ?? DateTime.now().toIso8601String();
    final nowKey = curTimeIso.substring(0, 13);
    int startIdx = hTimes.indexWhere((t) => t.substring(0, 13).compareTo(nowKey) >= 0);
    if (startIdx < 0) startIdx = 0;

    final minutely15 = data['minutely_15'] as Map<String, dynamic>?;
    final nowcast = parseNowcast15Min(minutely15);

    final hourly24 = <HourlyPoint>[];
    for (int i = startIdx; i < (startIdx + 25).clamp(0, hTimes.length); i++) {
      final isNow = i == startIdx;
      hourly24.add(
        HourlyPoint(
          timeIso: hTimes[i],
          hourLabel: isNow ? 'Agora' : hTimes[i].substring(11, 16),
          temp: (hourly['temperature_2m'][i] as num).toDouble(),
          apparentTemp:
              ((hourly['apparent_temperature'][i] as num?) ?? (hourly['temperature_2m'][i] as num))
                  .toDouble(),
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
    final sunrises = (daily['sunrise'] as List).cast<String>();
    final sunsets = (daily['sunset'] as List).cast<String>();
    final daily7 = <DailyPoint>[];
    for (int i = 0; i < math.min(7, dTimes.length); i++) {
      daily7.add(
        DailyPoint(
          dateIso: dTimes[i],
          weatherCode: ((daily['weather_code'][i] as num?) ?? 0).round(),
          tempMax: (daily['temperature_2m_max'][i] as num).toDouble(),
          tempMin: (daily['temperature_2m_min'][i] as num).toDouble(),
          apparentMax:
              ((daily['apparent_temperature_max'][i] as num?) ?? (daily['temperature_2m_max'][i] as num))
                  .toDouble(),
          rainProbMax: ((daily['precipitation_probability_max'][i] as num?) ?? 0).round(),
          rainSum: ((daily['precipitation_sum'][i] as num?) ?? 0).toDouble(),
          uvMax: ((daily['uv_index_max'][i] as num?) ?? 0).toDouble(),
          windMax: ((daily['wind_speed_10m_max'][i] as num?) ?? 0).toDouble(),
          sunriseIso: i < sunrises.length ? sunrises[i] : '',
          sunsetIso: i < sunsets.length ? sunsets[i] : '',
        ),
      );
    }

    final currentTemp = (cur['temperature_2m'] as num).toDouble();
    final apparentTemp = (cur['apparent_temperature'] as num).toDouble();
    final humidity = ((cur['relative_humidity_2m'] as num?) ?? 50).round();
    final windGusts = ((cur['wind_gusts_10m'] as num?) ?? 0).toDouble();

    final analysis = _buildDailyAnalysis(
      currentTemp: currentTemp,
      apparentTemp: apparentTemp,
      humidity: humidity,
      next24: hourly24,
      today: daily7.isNotEmpty ? daily7[0] : null,
      tomorrow: daily7.length > 1 ? daily7[1] : null,
      metConsensus: metConsensus,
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
      sunriseIso: daily7.isNotEmpty ? daily7.first.sunriseIso : '',
      sunsetIso: daily7.isNotEmpty ? daily7.first.sunsetIso : '',
      hourly24: hourly24,
      daily7: daily7,
      officialAlerts: officialAlerts,
      analysis: analysis,
      nowcast: nowcast,
      sourcesUsed: sources,
      updatedAt: DateTime.now(),
    );
  }

  /// Parses Open-Meteo's 15-minute resolution data (next 2 hours) to compute
  /// an exact rain ETA (0, 15, 30, 45, 60 min) and intensity class.
  static RainNowcast? parseNowcast15Min(Map<String, dynamic>? minutely15) {
    if (minutely15 == null) return null;
    final precips = (minutely15['precipitation'] as List?) ?? [];
    final codes = (minutely15['weather_code'] as List?) ?? [];
    final slots = math.min(6, precips.length); // 0..75 min ahead

    for (int i = 0; i < slots; i++) {
      final mm15 = ((precips[i] as num?) ?? 0).toDouble();
      final code = i < codes.length ? ((codes[i] as num?) ?? 0).round() : 0;
      final isStorm = code >= 95;
      // Convert 15-min accumulation to approximate hourly rate (mm/h)
      final ratePerHour = mm15 * 4.0;

      if (isStorm || mm15 >= 0.15) {
        final minutesAway = i * 15;
        if (isStorm || ratePerHour >= 7.0) {
          return RainNowcast(
            minutesAway: minutesAway,
            intensityLabel: isStorm ? 'Tempestade' : 'Chuva forte',
            precipitationMm: ratePerHour,
            isStorm: isStorm,
            severity: AlertSeverity.severe,
          );
        }
        if (ratePerHour >= 2.2) {
          return RainNowcast(
            minutesAway: minutesAway,
            intensityLabel: 'Chuva moderada',
            precipitationMm: ratePerHour,
            isStorm: false,
            severity: AlertSeverity.warning,
          );
        }
        return RainNowcast(
          minutesAway: minutesAway,
          intensityLabel: 'Chuva leve',
          precipitationMm: ratePerHour,
          isStorm: false,
          severity: AlertSeverity.attention,
        );
      }
    }
    return null;
  }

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

  Future<List<OfficialAlert>> _fetchInmetAlerts(String uf) async {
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

      final alerts = <OfficialAlert>[];
      final seen = <String>{};
      final targetUf = uf.toUpperCase();
      for (final item in list) {
        if (item is! Map) continue;

        // Strictly verify the alert belongs to the user's state (never another state!)
        if (!_alertMatchesUf(item, targetUf)) continue;

        final title = (item['descricao'] ?? item['evento'] ?? 'Aviso Meteorológico').toString().trim();
        if (seen.contains(title.toLowerCase())) continue;
        seen.add(title.toLowerCase());

        final sevText = (item['severidade'] ?? item['nivel'] ?? '').toString().toLowerCase();
        final reason = (item['riscos'] ?? item['aviso'] ?? '').toString().trim();
        final instructions = (item['instrucoes'] ?? '').toString().trim();

        final severity = sevText.contains('grande') || sevText.contains('vermelho')
            ? AlertSeverity.severe
            : sevText.contains('perigo') || sevText.contains('laranja')
                ? AlertSeverity.warning
                : AlertSeverity.attention;

        final rawDate = (item['inicio'] ??
                item['data_inicio'] ??
                item['publicado_em'] ??
                item['created_at'] ??
                '')
            .toString()
            .trim();
        final postedAt = rawDate.isNotEmpty ? DateTime.tryParse(rawDate) : null;

        alerts.add(OfficialAlert(
          severity: severity,
          uf: uf,
          title: title,
          reason: reason.isNotEmpty
              ? reason
              : 'Boletim oficial emitido pelo INMET para a região ($uf).',
          instructions: instructions.isNotEmpty
              ? instructions
              : 'Acompanhe as condições locais e evite áreas de risco durante o período do aviso.',
          postedAt: postedAt,
        ));
        if (alerts.length >= 1) break;
      }
      return alerts;
    } catch (_) {
      return [];
    }
  }

  /// Our own plain-language daily + tomorrow analysis with actionable protection tips.
  DailyAnalysis _buildDailyAnalysis({
    required double currentTemp,
    required double apparentTemp,
    required int humidity,
    required List<HourlyPoint> next24,
    required DailyPoint? today,
    required DailyPoint? tomorrow,
    required _MetNorwayCheck? metConsensus,
  }) {
    final todayMax = today?.tempMax ?? currentTemp;
    final todayFeelsMax = today?.apparentMax ?? apparentTemp;
    final todayUv = today?.uvMax ?? 0;
    final todayRainProb = today?.rainProbMax ?? 0;
    final todayRainMm = today?.rainSum ?? 0;

    final minHum = next24.isNotEmpty
        ? math.min(humidity, next24.take(12).map((e) => e.humidity).reduce(math.min))
        : humidity;

    final tips = <String>[];
    AlertSeverity severity = AlertSeverity.safe;
    String badge = 'ANÁLISE DO DIA';
    String headline = 'Dia tranquilo e confortável';

    // Today's dominant condition
    final isHotToday = todayFeelsMax >= 31 || todayMax >= 30;
    final isExtremeHeatToday = todayFeelsMax >= 37 || todayMax >= 35;
    final isRainyToday = todayRainProb >= 55 || todayRainMm >= 2.5 || (metConsensus?.rainNext6h ?? 0) >= 1.0;
    final isStormToday = next24.take(12).any((h) => h.weatherCode >= 95);
    final isHighUvToday = todayUv >= 6;
    final isDryToday = minHum <= 30;

    if (isStormToday) {
      severity = AlertSeverity.severe;
      badge = 'ATENÇÃO · TEMPESTADE';
      headline = 'Possibilidade de chuva forte e trovoadas hoje';
      tips.add('Evite áreas abertas e estacionar sob árvores durante pancadas fortes.');
      tips.add('Leve guarda-chuva ou capa reforçada ao sair.');
    } else if (isExtremeHeatToday) {
      severity = AlertSeverity.severe;
      badge = 'CALOR EXTREMO';
      headline = 'Calor muito forte hoje — sensação de até ${todayFeelsMax.round()}°C';
      tips.add('Beba água com frequência, mesmo sem sede, e use roupas bem leves.');
      tips.add('Evite exposição direta ao sol e esforço físico entre 11h e 16h.');
    } else if (isHotToday) {
      severity = AlertSeverity.warning;
      badge = 'DIA QUENTE';
      headline = 'Calor intenso hoje, com máxima de ${todayMax.round()}°C';
      tips.add('Mantenha uma garrafa de água por perto e prefira ambientes ventilados.');
    } else if (isRainyToday) {
      severity = AlertSeverity.attention;
      badge = 'CHUVA PREVISTA';
      headline = 'Chuva prevista ao longo do dia ($todayRainProb% de chance)';
      tips.add('Leve guarda-chuva antes de sair de casa.');
    } else if (todayMax <= 17) {
      severity = AlertSeverity.attention;
      badge = 'DIA FRIO';
      headline = 'Temperatura amena a fria hoje (máxima de ${todayMax.round()}°C)';
      tips.add('Separe um agasalho para o fim da tarde e a noite.');
    }

    if (isHighUvToday) {
      if (severity == AlertSeverity.safe) {
        severity = AlertSeverity.attention;
        badge = 'SOL FORTE · UV ${todayUv.round()}';
        headline = 'Radiação solar alta hoje (UV ${todayUv.round()})';
      }
      tips.add('Passe protetor solar (FPS 30+), use óculos escuros e boné sob o sol.');
    }

    if (isDryToday) {
      tips.add('Umidade baixa ($minHum%): hidrate-se bem e evite exercícios sob sol forte.');
    }

    // Today's plain summary sentence
    final todayParts = <String>[
      'Hoje varia entre ${(today?.tempMin ?? currentTemp).round()}° e ${todayMax.round()}°C',
      if (isHighUvToday) 'com sol forte (UV ${todayUv.round()})' else 'com UV ${uvLabel(todayUv).toLowerCase()}',
      if (isRainyToday) 'e chance de chuva de $todayRainProb% (${todayRainMm.toStringAsFixed(1)} mm).' else 'e pouca chance de chuva.',
    ];
    final todayDetail = todayParts.join(', ');

    // Tomorrow's forward-looking warning!
    String tomorrowDetail = 'Amanhã segue com tempo estável.';
    if (tomorrow != null) {
      final tomHot = tomorrow.apparentMax >= 31 || tomorrow.tempMax >= 30;
      final tomHighUv = tomorrow.uvMax >= 7;
      final tomRain = tomorrow.rainProbMax >= 55 || tomorrow.rainSum >= 2.5;

      if (tomHot && tomHighUv) {
        tomorrowDetail =
            'Amanhã será bem quente (até ${tomorrow.tempMax.round()}°C) e com muito sol (UV ${tomorrow.uvMax.round()}) — já deixe protetor solar e roupas leves separados.';
      } else if (tomHighUv) {
        tomorrowDetail =
            'Amanhã terá muito sol forte (UV ${tomorrow.uvMax.round()}, máx. ${tomorrow.tempMax.round()}°C) — proteja a pele ao sair.';
      } else if (tomHot) {
        tomorrowDetail =
            'Amanhã o calor continua forte, chegando a ${tomorrow.tempMax.round()}°C (sensação de ${tomorrow.apparentMax.round()}°C).';
      } else if (tomRain) {
        tomorrowDetail =
            'Amanhã tem previsão de chuva (${tomorrow.rainProbMax}% de chance, ${tomorrow.rainSum.toStringAsFixed(1)} mm) — já se programe com guarda-chuva.';
      } else {
        tomorrowDetail =
            'Amanhã fica entre ${tomorrow.tempMin.round()}° e ${tomorrow.tempMax.round()}°C, com ${wmoShortLabel(tomorrow.weatherCode).toLowerCase()}.';
      }
    }

    if (tips.isEmpty) {
      tips.add('Clima agradável para atividades ao ar livre. Mantenha a hidratação normal.');
    }

    final sourcesLabel = metConsensus != null
        ? 'Baseado no consenso Open-Meteo + MET Norway'
        : 'Baseado em Open-Meteo (ECMWF)';

    return DailyAnalysis(
      severity: severity,
      badge: badge,
      headline: headline,
      todayDetail: todayDetail,
      tomorrowDetail: tomorrowDetail,
      protectionTips: tips.take(3).toList(),
      sourcesLabel: sourcesLabel,
    );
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

  /// Verifies that an INMET JSON alert explicitly applies to [targetUf].
  static bool _alertMatchesUf(Map<dynamic, dynamic> item, String targetUf) {
    final fields = [
      item['uf'],
      item['estado'],
      item['estados'],
      item['sigla_uf'],
      item['regioes'],
      item['areas'],
    ];
    final hasAnyStateField = fields.any((f) => f != null && f.toString().trim().isNotEmpty);
    if (!hasAnyStateField) return true; // Endpoint already filtered by ?uf= and omitted field

    final ufRegex = RegExp(r'(^|[^A-Z])' + RegExp.escape(targetUf) + r'([^A-Z]|$)');
    for (final f in fields) {
      if (f == null) continue;
      if (f is List) {
        for (final entry in f) {
          final txt = entry.toString().toUpperCase().trim();
          if (txt == targetUf || extractBrazilianUf(txt) == targetUf || ufRegex.hasMatch(txt)) {
            return true;
          }
        }
      } else {
        final txt = f.toString().toUpperCase().trim();
        if (txt == targetUf || extractBrazilianUf(txt) == targetUf || ufRegex.hasMatch(txt)) {
          return true;
        }
      }
    }
    return false;
  }

  static String? extractBrazilianUf(String admin) {
    if (admin.trim().isEmpty) return null;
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

    // Support both "SP" / "Goiás" and "Goiânia, GO" / "Campinas, São Paulo"
    final parts = admin.split(',').map((s) => s.trim().toLowerCase()).toList().reversed;
    for (final part in parts) {
      final hit = map[part];
      if (hit != null) return hit;
    }
    return null;
  }

  static String windDirLabel(int deg) {
    const dirs = ['Norte', 'Nordeste', 'Leste', 'Sudeste', 'Sul', 'Sudoeste', 'Oeste', 'Noroeste'];
    return dirs[((deg % 360) / 45).round() % 8];
  }

  static String uvLabel(double uv) {
    if (uv < 3) return 'Baixo';
    if (uv < 6) return 'Moderado';
    if (uv < 8) return 'Alto';
    if (uv < 11) return 'Muito alto';
    return 'Extremo';
  }

  static String humidityLabel(int h) {
    if (h <= 25) return 'Muito seco';
    if (h <= 38) return 'Ar seco';
    if (h >= 82) return 'Muito úmido';
    return 'Confortável';
  }

  static String wmoHeadline(int code, bool isDay) {
    if (code == 0) return isDay ? 'Céu aberto' : 'Noite limpa';
    if (code == 1 || code == 2) return isDay ? 'Sol entre nuvens' : 'Poucas nuvens';
    if (code == 3) return 'Céu nublado';
    if (code == 45 || code == 48) return 'Neblina';
    if (code >= 51 && code <= 57) return 'Garoa leve';
    if ((code >= 61 && code <= 67) || (code >= 80 && code <= 82)) return 'Chuva na região';
    if (code >= 95) return 'Tempestade';
    return 'Tempo estável';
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

  static String dayGuidance(DailyPoint day) {
    if (day.weatherCode >= 95) {
      return 'Possibilidade de trovoadas. Evite locais abertos durante a chuva forte e leve guarda-chuva.';
    }
    if (day.apparentMax >= 35 || day.tempMax >= 34) {
      return 'Calor muito intenso previsto. Hidrate-se constantemente, use roupas leves e evite sol direto à tarde.';
    }
    if (day.rainProbMax >= 55 || day.rainSum >= 2.5) {
      return 'Chuva prevista ao longo do dia (${day.rainSum.toStringAsFixed(1)} mm). Vale levar guarda-chuva.';
    }
    if (day.uvMax >= 7) {
      return 'Sol forte durante o dia (UV ${day.uvMax.round()}). Use protetor solar e óculos escuros ao sair.';
    }
    if (day.tempMax <= 18) {
      return 'Dia mais frio. Separe um agasalho confortável, principalmente para a manhã e a noite.';
    }
    return 'Dia equilibrado e agradável, ideal para atividades ao ar livre.';
  }
}

class _MetNorwayCheck {
  const _MetNorwayCheck({required this.rainNext6h, required this.maxTemp6h});
  final double rainNext6h;
  final double maxTemp6h;
}
