import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../services/weather_service.dart';
import '../theme/atmospheric_theme.dart';
import '../widgets/advisory_ribbon.dart';
import '../widgets/inverted_curve_card.dart';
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
  int _sheetTab = 0; // 0 = Hoje, 1 = 10 Dias, 2 = Detalhes
  int _selectedHourIdx = 0;
  late final AnimationController _floatCtrl;

  @override
  void initState() {
    super.initState();
    _floatCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat(reverse: true);
  }

  @override
  void didUpdateWidget(covariant OverviewTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location.id != widget.location.id) {
      _selectedHourIdx = 0;
    }
  }

  @override
  void dispose() {
    _floatCtrl.dispose();
    super.dispose();
  }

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
              child: Text('Tentar novamente', style: TextStyle(color: p.accent, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
    }

    final data = widget.snapshot!;
    final today = data.daily10.isNotEmpty ? data.daily10.first : null;
    final activeHour = data.hourly24.isNotEmpty
        ? data.hourly24[_selectedHourIdx.clamp(0, data.hourly24.length - 1)]
        : null;

    final shownTemp = _selectedHourIdx == 0 ? data.temp : (activeHour?.temp ?? data.temp);
    final shownFeels = _selectedHourIdx == 0
        ? data.apparentTemp
        : (activeHour?.apparentTemp ?? data.apparentTemp);
    final shownCode = _selectedHourIdx == 0
        ? data.weatherCode
        : (activeHour?.weatherCode ?? data.weatherCode);
    final shownIsDay = _selectedHourIdx == 0 ? data.isDay : (activeHour?.isDay ?? data.isDay);

    final updatedLabel =
        '${data.updatedAt.hour.toString().padLeft(2, '0')}:${data.updatedAt.minute.toString().padLeft(2, '0')}';

    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      color: p.accent,
      backgroundColor: p.bgMid,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(parent: BouncingScrollPhysics()),
        padding: EdgeInsets.zero,
        children: [
          // =================================================================
          // UPPER SKY STAGE — Full-bleed asymmetric editorial hero
          // =================================================================
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Bar: City Selector + Subtle Live Status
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
                                      fontSize: 20,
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
                              _selectedHourIdx == 0
                                  ? '${widget.location.admin.isNotEmpty ? '${widget.location.admin} · ' : ''}Agora ($updatedLabel)'
                                  : 'Prévia das ${activeHour?.hourLabel ?? ''}',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w500,
                                color: p.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // Clean circular Locations button (like Ref 2 & Ref 4)
                    GestureDetector(
                      onTap: widget.onOpenLocations,
                      child: Container(
                        width: 42,
                        height: 42,
                        decoration: BoxDecoration(
                          color: p.surfaceStrong,
                          shape: BoxShape.circle,
                          border: Border.all(color: p.borderSubtle),
                        ),
                        child: Center(
                          child: UiIcon('search', size: 18, color: p.textPrimary),
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 18),

                // Asymmetric Hero: Floating Meteocons SVG + Editorial Headline
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 320),
                        child: Text(
                          WeatherService.wmoHeadline(shownCode, shownIsDay),
                          key: ValueKey('$shownCode-$shownIsDay'),
                          style: GoogleFonts.spaceGrotesk(
                            fontSize: 30,
                            fontWeight: FontWeight.w500,
                            height: 1.06,
                            letterSpacing: -0.8,
                            color: p.textPrimary,
                          ),
                        ),
                      ),
                    ),
                    AnimatedBuilder(
                      animation: _floatCtrl,
                      builder: (context, child) {
                        final dy = math.sin(_floatCtrl.value * math.pi) * -7.0;
                        return Transform.translate(offset: Offset(0, dy), child: child);
                      },
                      child: AnimatedSwitcher(
                        duration: const Duration(milliseconds: 350),
                        child: WeatherAssetIcon(
                          key: ValueKey('art-$shownCode-$shownIsDay'),
                          weatherCode: shownCode,
                          isDay: shownIsDay,
                          size: 132,
                        ),
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 8),

                // Sculptural Temperature + Vertical Editorial Divider
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    TweenAnimationBuilder<double>(
                      tween: Tween<double>(end: shownTemp),
                      duration: const Duration(milliseconds: 420),
                      curve: Curves.easeOutCubic,
                      builder: (_, value, _) => Text(
                        '${value.round()}°',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 88,
                          fontWeight: FontWeight.w400,
                          height: 0.88,
                          letterSpacing: -4.5,
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 18),
                    Container(
                      width: 1.2,
                      height: 54,
                      color: p.borderSubtle,
                    ),
                    const SizedBox(width: 18),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Sensação ${shownFeels.round()}°',
                            style: GoogleFonts.spaceGrotesk(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: p.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          if (today != null)
                            Text(
                              'Máx ${today.tempMax.round()}° · Mín ${today.tempMin.round()}°',
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 13,
                                fontWeight: FontWeight.w500,
                                color: p.textSecondary,
                              ),
                            ),
                          const SizedBox(height: 4),
                          Text(
                            data.dailySummary,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 12,
                              height: 1.3,
                              color: p.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),

                // Unique Interactive Advisory Ribbon (only appears when there is a real alert)
                if (data.alerts.isNotEmpty) ...[
                  const SizedBox(height: 18),
                  AdvisoryRibbon(palette: p, alerts: data.alerts),
                ],
              ],
            ),
          ),

          const SizedBox(height: 24),

          // =================================================================
          // COHESIVE ARCHITECTURAL BOTTOM SHEET (Ref 1 + Ref 4 fusion)
          // =================================================================
          AnimatedContainer(
            duration: const Duration(milliseconds: 500),
            padding: const EdgeInsets.fromLTRB(22, 18, 22, 34),
            decoration: BoxDecoration(
              color: p.surface,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(34),
                topRight: Radius.circular(34),
              ),
              border: Border(
                top: BorderSide(color: p.borderSubtle, width: 1.1),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Subtle sheet handle
                Center(
                  child: Container(
                    width: 38,
                    height: 4,
                    decoration: BoxDecoration(
                      color: p.borderSubtle,
                      borderRadius: BorderRadius.circular(99),
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Segmented Editorial Tab Bar (Hoje | 10 Dias | Detalhes)
                Container(
                  padding: const EdgeInsets.all(4),
                  decoration: BoxDecoration(
                    color: p.surfaceStrong,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: p.borderSubtle),
                  ),
                  child: Row(
                    children: [
                      _sheetTabBtn('Hoje', 0, p),
                      _sheetTabBtn('10 Dias', 1, p),
                      _sheetTabBtn('Detalhes', 2, p),
                    ],
                  ),
                ),

                const SizedBox(height: 20),

                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 280),
                  switchInCurve: Curves.easeOutCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: SlideTransition(
                      position: Tween<Offset>(
                        begin: const Offset(0, 0.04),
                        end: Offset.zero,
                      ).animate(anim),
                      child: child,
                    ),
                  ),
                  child: _sheetTab == 0
                      ? _buildTodayView(data, p)
                      : _sheetTab == 1
                          ? _buildTenDayView(data.daily10, p)
                          : _buildDetailsView(data, p),
                ),

                const SizedBox(height: 20),
                Center(
                  child: Text(
                    'Fontes: ${data.sourcesUsed.join(' + ')}',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11.5,
                      color: p.textMuted,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _sheetTabBtn(String label, int index, AtmosphericPalette p) {
    final active = _sheetTab == index;
    return Expanded(
      child: GestureDetector(
        onTap: () => setState(() => _sheetTab = index),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: active ? p.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Center(
            child: Text(
              label,
              style: GoogleFonts.spaceGrotesk(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: active ? p.accentInk : p.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildTodayView(WeatherSnapshot data, AtmosphericPalette p) {
    return Column(
      key: const ValueKey('tab-today'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 126,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: data.hourly24.length,
            separatorBuilder: (_, _) => const SizedBox(width: 9),
            itemBuilder: (context, index) {
              final h = data.hourly24[index];
              final selected = index == _selectedHourIdx;
              return GestureDetector(
                onTap: () => setState(() => _selectedHourIdx = index),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 240),
                  width: 66,
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
                  decoration: BoxDecoration(
                    color: selected ? p.accent : p.surfaceStrong,
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(
                      color: selected ? Colors.transparent : p.borderSubtle,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        h.hourLabel,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: selected ? p.accentInk : p.textSecondary,
                        ),
                      ),
                      WeatherAssetIcon(
                        weatherCode: h.weatherCode,
                        isDay: h.isDay,
                        size: 28,
                      ),
                      Text(
                        h.rainProb >= 20 ? '${h.rainProb}%' : '',
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: selected ? p.accentInk : p.accent,
                        ),
                      ),
                      Text(
                        '${h.temp.round()}°',
                        style: GoogleFonts.spaceGrotesk(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: selected ? p.accentInk : p.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        InvertedCurveCard(palette: p, hours: data.hourly24),
      ],
    );
  }

  Widget _buildTenDayView(List<DailyPoint> days, AtmosphericPalette p) {
    if (days.isEmpty) return const SizedBox.shrink();
    final globalMin = days.map((d) => d.tempMin).reduce(math.min);
    final globalMax = days.map((d) => d.tempMax).reduce(math.max);
    final span = math.max(1.0, globalMax - globalMin);

    return Column(
      key: const ValueKey('tab-10days'),
      children: List.generate(days.length, (i) {
        final d = days[i];
        final startFrac = ((d.tempMin - globalMin) / span).clamp(0.0, 1.0);
        final endFrac = ((d.tempMax - globalMin) / span).clamp(0.0, 1.0);

        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Row(
            children: [
              SizedBox(
                width: 78,
                child: Text(
                  _formatDayLabel(d.dateIso, i),
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: i == 0 ? FontWeight.w700 : FontWeight.w600,
                    color: p.textPrimary,
                  ),
                ),
              ),
              WeatherAssetIcon(weatherCode: d.weatherCode, isDay: true, size: 28),
              const SizedBox(width: 8),
              SizedBox(
                width: 36,
                child: Text(
                  d.rainProbMax >= 20 ? '${d.rainProbMax}%' : '',
                  textAlign: TextAlign.right,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: p.accent,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              SizedBox(
                width: 28,
                child: Text(
                  '${d.tempMin.round()}°',
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 13.5,
                    color: p.textMuted,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: LayoutBuilder(
                  builder: (context, c) {
                    final left = c.maxWidth * startFrac;
                    final width = math.max(10.0, c.maxWidth * (endFrac - startFrac));
                    return Stack(
                      children: [
                        Container(
                          height: 5,
                          decoration: BoxDecoration(
                            color: p.borderSubtle,
                            borderRadius: BorderRadius.circular(99),
                          ),
                        ),
                        Positioned(
                          left: left,
                          width: width,
                          child: Container(
                            height: 5,
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [p.textSecondary, p.accent],
                              ),
                              borderRadius: BorderRadius.circular(99),
                            ),
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              SizedBox(
                width: 30,
                child: Text(
                  '${d.tempMax.round()}°',
                  textAlign: TextAlign.right,
                  style: GoogleFonts.spaceGrotesk(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: p.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        );
      }),
    );
  }

  Widget _buildDetailsView(WeatherSnapshot data, AtmosphericPalette p) {
    final rainProbNow = data.hourly24.isNotEmpty ? data.hourly24.first.rainProb : 0;
    final items = [
      (
        icon: 'droplet',
        title: 'Chuva agora',
        value: '$rainProbNow%',
        note: '${data.precipitation.toStringAsFixed(1)} mm acumulados',
      ),
      (
        icon: 'wind',
        title: 'Vento',
        value: '${data.windSpeed.round()} km/h',
        note: 'Rajadas de ${data.windGusts.round()} km/h · ${WeatherService.windDirLabel(data.windDirection)}',
      ),
      (
        icon: 'gauge',
        title: 'Umidade do ar',
        value: '${data.humidity}%',
        note: data.humidity <= 30
            ? 'Ar seco — hidrate-se'
            : data.humidity >= 80
                ? 'Ar bem úmido'
                : 'Ar confortável',
      ),
      (
        icon: 'cloud-sun',
        title: 'Sol e Pressão',
        value: WeatherService.uvLabel(data.uvIndex),
        note: '${data.pressure.round()} hPa · Orvalho ${data.dewPoint.round()}°',
      ),
    ];

    return GridView.builder(
      key: const ValueKey('tab-details'),
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.38,
      ),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final item = items[i];
        return Container(
          padding: const EdgeInsets.all(15),
          decoration: BoxDecoration(
            color: p.surfaceStrong,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: p.borderSubtle),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  UiIcon(item.icon, size: 16, color: p.accent),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      item.title,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: p.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              Text(
                item.value,
                style: GoogleFonts.spaceGrotesk(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: p.textPrimary,
                ),
              ),
              Text(
                item.note,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  color: p.textSecondary,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _formatDayLabel(String iso, int index) {
    if (index == 0) return 'Hoje';
    if (index == 1) return 'Amanhã';
    final parts = iso.split('-').map(int.parse).toList();
    final dt = DateTime(parts[0], parts[1], parts[2]);
    const weekdays = ['Seg', 'Ter', 'Qua', 'Qui', 'Sex', 'Sáb', 'Dom'];
    return '${weekdays[dt.weekday - 1]}, ${dt.day}';
  }
}
