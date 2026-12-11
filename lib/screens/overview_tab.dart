import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../services/weather_service.dart';
import '../theme/atmospheric_theme.dart';
import '../widgets/day_detail_sheet.dart';
import '../widgets/hourly_scrubber_card.dart';
import '../widgets/liquid_glass.dart';
import '../widgets/notification_sheet.dart';
import '../widgets/sun_arc_card.dart';
import '../widgets/ui_icon.dart';
import '../widgets/weather_asset.dart';

class OverviewTab extends StatefulWidget {
  const OverviewTab({
    super.key,
    required this.palette,
    required this.location,
    required this.snapshot,
    required this.isLoading,
    required this.onOpenLocations,
    required this.onRefresh,
  });

  final AtmosphericPalette palette;
  final SavedLocation location;
  final WeatherSnapshot? snapshot;
  final bool isLoading;
  final VoidCallback onOpenLocations;
  final Future<void> Function() onRefresh;

  @override
  State<OverviewTab> createState() => _OverviewTabState();
}

class _OverviewTabState extends State<OverviewTab>
    with SingleTickerProviderStateMixin {
  late final AnimationController _floatCtrl;
  bool _showAnalysisTips = false;
  bool _showOfficialTips = false;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    super.dispose();
  }

  Color _severityColor(AlertSeverity sev, AtmosphericPalette p) => switch (sev) {
        AlertSeverity.severe => p.alertSevere,
        AlertSeverity.warning => p.alertWarning,
        AlertSeverity.attention => p.alertAttention,
        AlertSeverity.safe => p.alertSafe,
      };

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    if (widget.snapshot == null && widget.isLoading) {
      return Center(
        child: CircularProgressIndicator(color: p.accent, strokeWidth: 2.2),
      );
    }

    if (widget.snapshot == null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UiIcon('cloud-off', size: 36, color: p.textMuted),
            const SizedBox(height: 12),
            Text(
              'Sem conexão com a previsão.',
              style: GoogleFonts.plusJakartaSans(fontSize: 14, color: p.textSecondary),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: widget.onRefresh,
              child: Text(
                'Tentar novamente',
                style: TextStyle(color: p.accent, fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    final data = widget.snapshot!;
    final today = data.daily7.isNotEmpty ? data.daily7.first : null;
    final updatedLabel =
        '${data.updatedAt.hour.toString().padLeft(2, '0')}:${data.updatedAt.minute.toString().padLeft(2, '0')}';

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: p.accent,
      backgroundColor: p.bgMid,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 38),
        children: [
          // =================================================================
          // 1. TOP BAR — City selector + Search button
          // =================================================================
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: widget.onOpenLocations,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          UiIcon('map-pin', size: 16, color: p.accent),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              widget.location.name,
                              overflow: TextOverflow.ellipsis,
                              style: GoogleFonts.spaceGrotesk(
                                fontSize: 21,
                                fontWeight: FontWeight.w600,
                                letterSpacing: -0.4,
                                color: p.textPrimary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          UiIcon('chevron-right', size: 16, color: p.textMuted),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${widget.location.admin.isNotEmpty ? '${widget.location.admin} · ' : ''}Atualizado $updatedLabel',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          color: p.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  GestureDetector(
                    onTap: () => showNotificationSheet(
                      context,
                      palette: p,
                      location: widget.location,
                      snapshot: data,
                    ),
                    child: LiquidGlass(
                      palette: p,
                      borderRadius: 999,
                      padding: const EdgeInsets.all(11),
                      blur: 14,
                      child: UiIcon('bell', size: 18, color: p.textPrimary),
                    ),
                  ),
                  const SizedBox(width: 8),
                  GestureDetector(
                    onTap: widget.onOpenLocations,
                    child: LiquidGlass(
                      palette: p,
                      borderRadius: 999,
                      padding: const EdgeInsets.all(11),
                      blur: 14,
                      child: UiIcon('search', size: 18, color: p.textPrimary),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 22),

          // =================================================================
          // 2. CLEAN HERO — Focused ONLY on the day's temperature + live art
          // =================================================================
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TweenAnimationBuilder<double>(
                    tween: Tween<double>(end: data.temp),
                    duration: const Duration(milliseconds: 500),
                    curve: Curves.easeOutCubic,
                    builder: (_, value, _) => Text(
                      '${value.round()}°',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 92,
                        fontWeight: FontWeight.w400,
                        height: 0.88,
                        letterSpacing: -4.8,
                        color: p.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    WeatherService.wmoHeadline(data.weatherCode, data.isDay),
                    style: GoogleFonts.spaceGrotesk(
                      fontSize: 18,
                      fontWeight: FontWeight.w500,
                      color: p.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    today != null
                        ? 'Máx ${today.tempMax.round()}° · Mín ${today.tempMin.round()}° · Sens. ${data.apparentTemp.round()}°'
                        : 'Sensação ${data.apparentTemp.round()}°',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
              RepaintBoundary(
                child: AnimatedBuilder(
                  animation: _floatCtrl,
                  builder: (context, child) {
                    final dy = math.sin(_floatCtrl.value * math.pi) * -7.0;
                    return Transform.translate(offset: Offset(0, dy), child: child);
                  },
                  child: WeatherAssetIcon(
                    weatherCode: data.weatherCode,
                    isDay: data.isDay,
                    size: 134,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 26),

          // =================================================================
          // 3. DAYS OF THE WEEK (Liquid Glass capsules -> tap opens modal!)
          // =================================================================
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'DIAS DA SEMANA',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.1,
                  color: p.textSecondary,
                ),
              ),
              Text(
                'Toque em um dia para detalhes',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  color: p.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          SizedBox(
            height: 132,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              itemCount: data.daily7.length,
              separatorBuilder: (_, _) => const SizedBox(width: 10),
              itemBuilder: (context, index) {
                final day = data.daily7[index];
                final isToday = index == 0;
                return GestureDetector(
                  onTap: () => showDayDetailSheet(
                    context,
                    palette: p,
                    day: day,
                    dayIndex: index,
                  ),
                  child: SizedBox(
                    width: 84,
                    child: LiquidGlass(
                      palette: p,
                      borderRadius: 24,
                      padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                      blur: 14,
                      highlight: isToday,
                      borderColor: isToday ? p.accent.withValues(alpha: 0.7) : null,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _shortDayLabel(day.dateIso, index),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isToday ? p.accent : p.textPrimary,
                            ),
                          ),
                          WeatherAssetIcon(
                            weatherCode: day.weatherCode,
                            isDay: true,
                            size: 32,
                          ),
                          Text(
                            '${day.tempMax.round()}° / ${day.tempMin.round()}°',
                            maxLines: 1,
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                          Text(
                            day.rainProbMax >= 20 ? '${day.rainProbMax}% chuva' : 'Seco',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10,
                              fontWeight: FontWeight.w600,
                              color: day.rainProbMax >= 20 ? p.accent : p.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          const SizedBox(height: 18),

          // =================================================================
          // 4. CONTINUOUS 24-HOUR DRAG SCRUBBER (Liquid Glass)
          // =================================================================
          HourlyScrubberCard(palette: p, hours: data.hourly24),

          const SizedBox(height: 18),

          // =================================================================
          // 5 & 6. ALERTS — Smart Priority:
          // INMET goes on top ONLY if posted within the last 24h;
          // otherwise, our own Daily Analysis stays on top!
          // Main info always open; protection tips collapsible on tap.
          // =================================================================
          ..._buildOrderedAlerts(data, p),

          const SizedBox(height: 18),

          // =================================================================
          // 7. LIQUID GLASS ATMOSPHERIC INFO GRID (Umidade, UV, Sol, Vento)
          // =================================================================
          Row(
            children: [
              Expanded(child: _buildHumidityCard(data, p)),
              const SizedBox(width: 12),
              Expanded(child: _buildUvCard(data, p)),
            ],
          ),
          const SizedBox(height: 12),
          SunArcCard(
            palette: p,
            sunriseIso: data.sunriseIso,
            sunsetIso: data.sunsetIso,
          ),
          const SizedBox(height: 12),
          _buildWindPressureCard(data, p),

          const SizedBox(height: 18),
          Center(
            child: Text(
              'Fontes confiáveis: ${data.sourcesUsed.join(' · ')}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                color: p.textMuted,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildOrderedAlerts(WeatherSnapshot data, AtmosphericPalette p) {
    final hasRecentInmet = data.officialAlerts.any((a) => a.isRecent);
    final officialWidgets = data.officialAlerts
        .map((o) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildOfficialAlertCard(o, p),
            ))
        .toList();
    final analysisWidget = Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _buildDailyAnalysisCard(data.analysis, p),
    );

    if (hasRecentInmet) {
      return [...officialWidgets, analysisWidget];
    }
    return [analysisWidget, ...officialWidgets];
  }

  Widget _buildOfficialAlertCard(OfficialAlert alert, AtmosphericPalette p) {
    final c = _severityColor(alert.severity, p);
    return LiquidGlass(
      palette: p,
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      borderColor: c.withValues(alpha: 0.55),
      highlight: alert.isRecent,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.18),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  'ALERTA OFICIAL · INMET (${alert.uf})',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: c,
                  ),
                ),
              ),
              if (!alert.isRecent)
                Text(
                  'Em vigor',
                  style: GoogleFonts.plusJakartaSans(fontSize: 11, color: p.textMuted),
                ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            alert.title,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            alert.reason,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              height: 1.4,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => setState(() => _showOfficialTips = !_showOfficialTips),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _showOfficialTips ? 'Ocultar cuidados' : 'Ver cuidados',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c,
                  ),
                ),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: _showOfficialTips ? 0.25 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: UiIcon('chevron-right', size: 14, color: c),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: _showOfficialTips
                ? Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      alert.instructions,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12.5,
                        height: 1.4,
                        color: p.textPrimary,
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildDailyAnalysisCard(DailyAnalysis analysis, AtmosphericPalette p) {
    final c = _severityColor(analysis.severity, p);
    return LiquidGlass(
      palette: p,
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      borderColor: c.withValues(alpha: 0.42),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: c.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  analysis.badge,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.7,
                    color: c,
                  ),
                ),
              ),
              Text(
                'Weather Clear',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: p.textMuted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            analysis.headline,
            style: GoogleFonts.spaceGrotesk(
              fontSize: 15.5,
              fontWeight: FontWeight.w700,
              height: 1.2,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            analysis.tomorrowDetail,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13,
              height: 1.4,
              color: p.textSecondary,
            ),
          ),
          const SizedBox(height: 10),
          GestureDetector(
            onTap: () => setState(() => _showAnalysisTips = !_showAnalysisTips),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _showAnalysisTips ? 'Ocultar cuidados e resumo' : 'Ver cuidados e detalhes',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: c,
                  ),
                ),
                const SizedBox(width: 4),
                AnimatedRotation(
                  turns: _showAnalysisTips ? 0.25 : 0.0,
                  duration: const Duration(milliseconds: 200),
                  child: UiIcon('chevron-right', size: 14, color: c),
                ),
              ],
            ),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 240),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: _showAnalysisTips
                ? Padding(
                    padding: const EdgeInsets.only(top: 10),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          analysis.todayDetail,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 12.5,
                            height: 1.4,
                            color: p.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...analysis.protectionTips.map(
                          (tip) => Padding(
                            padding: const EdgeInsets.only(bottom: 5),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  margin: const EdgeInsets.only(top: 6),
                                  width: 5,
                                  height: 5,
                                  decoration: BoxDecoration(color: c, shape: BoxShape.circle),
                                ),
                                const SizedBox(width: 9),
                                Expanded(
                                  child: Text(
                                    tip,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 12.5,
                                      height: 1.38,
                                      color: p.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          analysis.sourcesLabel,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: p.textMuted,
                          ),
                        ),
                      ],
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  Widget _buildHumidityCard(WeatherSnapshot data, AtmosphericPalette p) {
    return LiquidGlass(
      palette: p,
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UiIcon('droplet', size: 15, color: p.accent),
              const SizedBox(width: 6),
              Text(
                'UMIDADE',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            '${data.humidity}%',
            style: GoogleFonts.spaceGrotesk(
              fontSize: 28,
              fontWeight: FontWeight.w700,
              color: p.textPrimary,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${WeatherService.humidityLabel(data.humidity)} · Orvalho ${data.dewPoint.round()}°',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              color: p.textSecondary,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildUvCard(WeatherSnapshot data, AtmosphericPalette p) {
    final uvNorm = (data.uvIndex / 11.0).clamp(0.0, 1.0);
    return LiquidGlass(
      palette: p,
      borderRadius: 24,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              UiIcon('cloud-sun', size: 15, color: p.accent),
              const SizedBox(width: 6),
              Text(
                'ÍNDICE UV',
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.9,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                data.uvIndex.toStringAsFixed(1),
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  WeatherService.uvLabel(data.uvIndex),
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: p.accent,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(
              value: uvNorm,
              minHeight: 5,
              backgroundColor: p.borderSubtle,
              valueColor: AlwaysStoppedAnimation<Color>(p.accent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWindPressureCard(WeatherSnapshot data, AtmosphericPalette p) {
    return LiquidGlass(
      palette: p,
      borderRadius: 24,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    UiIcon('wind', size: 15, color: p.accent),
                    const SizedBox(width: 6),
                    Text(
                      'VENTO',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${data.windSpeed.round()} km/h',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  '${WeatherService.windDirLabel(data.windDirection)} · Rajadas ${data.windGusts.round()} km/h',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          Container(width: 1, height: 42, color: p.borderSubtle),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    UiIcon('gauge', size: 15, color: p.accent),
                    const SizedBox(width: 6),
                    Text(
                      'PRESSÃO',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.9,
                        color: p.textSecondary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${data.pressure.round()} hPa',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
                Text(
                  data.pressure < 1008
                      ? 'Baixa · instável'
                      : data.pressure > 1020
                          ? 'Alta · tempo firme'
                          : 'Normal · estável',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11.5,
                    color: p.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _shortDayLabel(String iso, int index) {
    if (index == 0) return 'Hoje';
    if (index == 1) return 'Amanhã';
    final parts = iso.split('-').map(int.parse).toList();
    final dt = DateTime(parts[0], parts[1], parts[2]);
    const weekdays = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
    return weekdays[dt.weekday - 1];
  }
}
