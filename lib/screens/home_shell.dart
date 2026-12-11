import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/weather_models.dart';
import '../services/notification_service.dart';
import '../services/weather_service.dart';
import '../services/widget_sync_service.dart';
import '../theme/atmospheric_theme.dart';
import '../widgets/living_sky.dart';
import '../widgets/phone_notification_banner.dart';
import 'locations_tab.dart';
import 'overview_tab.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  static const _prefsKey = 'aerea_locations_v1';

  final WeatherService _service = WeatherService();
  DayPhase _currentPhase = AtmosphericPalette.detectPhase();
  bool _showingLocations = false;
  bool _loading = true;
  Timer? _clockTimer;

  List<SavedLocation> _locations = const [
    SavedLocation(id: 'sp', tag: 'Principal', name: 'São Paulo', admin: 'SP', lat: -23.5505, lon: -46.6333),
    SavedLocation(id: 'rj', tag: 'Monitorado', name: 'Rio de Janeiro', admin: 'RJ', lat: -22.9068, lon: -43.1729),
    SavedLocation(id: 'cwb', tag: 'Monitorado', name: 'Curitiba', admin: 'PR', lat: -25.4284, lon: -49.2733),
  ];

  String _activeId = 'sp';
  final Map<String, WeatherSnapshot> _cache = {};

  @override
  void initState() {
    super.initState();
    _bootstrap();
    _clockTimer = Timer.periodic(const Duration(minutes: 1), (_) {
      final next = AtmosphericPalette.detectPhase();
      if (next != _currentPhase && mounted) {
        setState(() => _currentPhase = next);
      }
    });
  }

  @override
  void dispose() {
    _clockTimer?.cancel();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    await NotificationService.instance.init();
    await _loadSavedLocations();
    await _fetchActive();
    _warmUpOthers();
  }

  Future<void> _loadSavedLocations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_prefsKey);
      if (raw != null) {
        final decoded = (jsonDecode(raw) as List)
            .map((e) => SavedLocation.fromJson(e as Map<String, dynamic>))
            .toList();
        if (decoded.isNotEmpty) {
          setState(() {
            _locations = decoded;
            _activeId = decoded.first.id;
          });
        }
      }
    } catch (_) {}
  }

  Future<void> _saveLocations() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        _prefsKey,
        jsonEncode(_locations.map((e) => e.toJson()).toList()),
      );
    } catch (_) {}
  }

  SavedLocation get _activeLocation =>
      _locations.firstWhere((l) => l.id == _activeId, orElse: () => _locations.first);

  Future<void> _fetchActive() async {
    setState(() => _loading = true);
    try {
      final loc = _activeLocation;
      final snap = await _service.fetchWeather(loc);
      if (!mounted) return;
      setState(() {
        _cache[loc.id] = snap;
        _loading = false;
      });
      // Automatically evaluate live alerts (with 2-hour cooldown) & sync Android widget
      NotificationService.instance.evaluateAndNotify(
        location: loc,
        snapshot: snap,
      );
      WidgetSyncService.sync(loc, snap);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _warmUpOthers() async {
    for (final loc in _locations) {
      if (loc.id == _activeId) continue;
      try {
        final snap = await _service.fetchWeather(loc);
        if (!mounted) return;
        setState(() => _cache[loc.id] = snap);
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = AtmosphericPalette.forPhase(_currentPhase);
    final activeSnap = _cache[_activeLocation.id];

    return AnimatedContainer(
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [palette.bgTop, palette.bgMid, palette.bgBottom],
          stops: const [0.0, 0.55, 1.0],
        ),
      ),
      child: Stack(
        children: [
          RepaintBoundary(
            child: LivingSky(
              palette: palette,
              weatherCode: activeSnap?.weatherCode ?? 0,
            ),
          ),
          Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              bottom: false,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 320),
                switchInCurve: Curves.easeOutCubic,
                transitionBuilder: (child, anim) => FadeTransition(
                  opacity: anim,
                  child: SlideTransition(
                    position: Tween<Offset>(
                      begin: const Offset(0.04, 0),
                      end: Offset.zero,
                    ).animate(anim),
                    child: child,
                  ),
                ),
                child: _showingLocations
                    ? LocationsTab(
                        key: const ValueKey('locations-view'),
                        palette: palette,
                        locations: _locations,
                        activeId: _activeLocation.id,
                        cache: _cache,
                        service: _service,
                        onBack: () => setState(() => _showingLocations = false),
                        onSelect: (id) {
                          setState(() {
                            _activeId = id;
                            _showingLocations = false;
                          });
                          if (!_cache.containsKey(id)) _fetchActive();
                        },
                        onAdd: (loc) {
                          setState(() {
                            _locations = [..._locations, loc];
                            _activeId = loc.id;
                            _showingLocations = false;
                          });
                          _saveLocations();
                          _fetchActive();
                        },
                        onDelete: (id) {
                          setState(() {
                            _locations = _locations.where((l) => l.id != id).toList();
                            if (_activeId == id && _locations.isNotEmpty) {
                              _activeId = _locations.first.id;
                            }
                          });
                          _saveLocations();
                        },
                      )
                    : OverviewTab(
                        key: const ValueKey('overview-view'),
                        palette: palette,
                        location: _activeLocation,
                        snapshot: activeSnap,
                        isLoading: _loading,
                        onOpenLocations: () => setState(() => _showingLocations = true),
                        onRefresh: _fetchActive,
                      ),
              ),
            ),
          ),
          PhoneNotificationBanner(palette: palette),
        ],
      ),
    );
  }
}
