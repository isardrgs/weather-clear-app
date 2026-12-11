import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/weather_models.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/weather_service.dart';
import '../services/widget_sync_service.dart';
import '../theme/atmospheric_theme.dart';
import '../widgets/living_sky.dart';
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
  bool _detectingGps = false;
  Timer? _clockTimer;

  List<SavedLocation> _locations = const [
    SavedLocation(id: 'sp', tag: 'Principal', name: 'São Paulo', admin: 'SP', lat: -23.5505, lon: -46.6333),
  ];

  String _activeId = 'sp';
  final Map<String, WeatherSnapshot> _cache = {};

  @override
  void initState() {
    super.initState();
    _bootstrap();
    _clockTimer = Timer.periodic(const Duration(minutes: 2), (_) {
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
    // Try real GPS first so the app shows the user's real city automatically
    await _useCurrentGps(silent: true);
    if (!_cache.containsKey(_activeLocation.id)) {
      await _fetchActive();
    }
  }

  Future<void> _useCurrentGps({bool silent = false}) async {
    if (_detectingGps) return;
    if (!silent && mounted) setState(() => _detectingGps = true);

    final gpsLoc = await LocationService.detectCurrentLocation();
    if (!mounted) return;

    if (gpsLoc != null) {
      final others = _locations.where((l) => l.id != 'gps').toList();
      setState(() {
        _locations = [gpsLoc, ...others];
        _activeId = 'gps';
        _showingLocations = false;
        _detectingGps = false;
      });
      await _saveLocations();
      await _fetchActive();
    } else {
      if (!silent) {
        setState(() => _detectingGps = false);
      }
    }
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
    if (mounted) setState(() => _loading = true);
    try {
      final loc = _activeLocation;
      final snap = await _service.fetchWeather(loc);
      if (!mounted) return;
      setState(() {
        _cache[loc.id] = snap;
        _loading = false;
      });
      // Only sync the Android home screen widget (NO in-app notification spam on open!)
      WidgetSyncService.sync(loc, snap);
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _lazyWarmLocations() async {
    for (final loc in _locations) {
      if (_cache.containsKey(loc.id)) continue;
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

    return Container(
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
          LivingSky(
            palette: palette,
            weatherCode: activeSnap?.weatherCode ?? 0,
          ),
          Scaffold(
            backgroundColor: Colors.transparent,
            body: SafeArea(
              bottom: false,
              child: _showingLocations
                  ? LocationsTab(
                      palette: palette,
                      locations: _locations,
                      activeId: _activeLocation.id,
                      cache: _cache,
                      service: _service,
                      detectingGps: _detectingGps,
                      onUseGps: () => _useCurrentGps(silent: false),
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
                      palette: palette,
                      location: _activeLocation,
                      snapshot: activeSnap,
                      isLoading: _loading,
                      onOpenLocations: () {
                        setState(() => _showingLocations = true);
                        _lazyWarmLocations();
                      },
                      onRefresh: _fetchActive,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
