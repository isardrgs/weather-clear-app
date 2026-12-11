import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/weather_models.dart';
import '../services/location_service.dart';
import '../services/notification_service.dart';
import '../services/weather_service.dart';
import '../services/widget_sync_service.dart';
import '../theme/atmospheric_theme.dart';
import '../widgets/living_sky.dart';
import '../widgets/ui_icon.dart';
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
  bool _gpsDeniedNoLocations = false;
  Timer? _clockTimer;

  List<SavedLocation> _locations = const [];
  String? _activeId;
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

    // If user already has a saved GPS location, open directly on it immediately
    // and silently refresh GPS neighborhood in background.
    final hasSavedGps = _locations.any((l) => l.id == 'gps');
    if (hasSavedGps) {
      setState(() => _activeId = 'gps');
      unawaited(_fetchActive());
      await _useCurrentGps(silent: true);
      return;
    }

    // First run (no saved GPS yet): wait for real GPS FIRST so we NEVER open in another state!
    await _useCurrentGps(silent: false);
    if (_locations.isEmpty && mounted) {
      setState(() {
        _loading = false;
        _gpsDeniedNoLocations = true;
      });
    } else if (_activeLocation != null && !_cache.containsKey(_activeLocation!.id)) {
      await _fetchActive();
    }
  }

  Future<void> _useCurrentGps({bool silent = false}) async {
    if (_detectingGps) return;
    if (!silent && mounted) setState(() => _detectingGps = true);

    final gpsLoc = await LocationService.detectCurrentLocation();
    if (!mounted) return;

    if (gpsLoc != null) {
      // Remove any old hardcoded 'sp' default if it was never explicitly added
      final others = _locations.where((l) => l.id != 'gps').toList();
      setState(() {
        _locations = [gpsLoc, ...others];
        _activeId = 'gps';
        _showingLocations = false;
        _detectingGps = false;
        _gpsDeniedNoLocations = false;
      });
      await _saveLocations();
      await _fetchActive();
    } else {
      if (mounted) {
        setState(() {
          _detectingGps = false;
          if (_locations.isEmpty) _gpsDeniedNoLocations = true;
        });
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
          // Ensure 'gps' is always pinned at index 0 if present
          final gps = decoded.where((l) => l.id == 'gps').firstOrNull;
          final others = decoded.where((l) => l.id != 'gps').toList();
          setState(() {
            _locations = gps != null ? [gps, ...others] : decoded;
            _activeId = _locations.first.id;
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

  SavedLocation? get _activeLocation {
    if (_locations.isEmpty) return null;
    return _locations.firstWhere((l) => l.id == _activeId, orElse: () => _locations.first);
  }

  Future<void> _fetchActive() async {
    final loc = _activeLocation;
    if (loc == null) return;
    if (mounted) setState(() => _loading = true);
    try {
      final snap = await _service.fetchWeather(loc);
      if (!mounted) return;
      setState(() {
        _cache[loc.id] = snap;
        _loading = false;
      });
      // Sync Android home screen widget with the primary GPS location
      final primaryLoc = _locations.where((l) => l.id == 'gps').firstOrNull ?? loc;
      if (primaryLoc.id == loc.id) {
        WidgetSyncService.sync(loc, snap);
      }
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
    final activeLoc = _activeLocation;
    final activeSnap = activeLoc != null ? _cache[activeLoc.id] : null;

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
                      activeId: activeLoc?.id ?? '',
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
                          _gpsDeniedNoLocations = false;
                        });
                        _saveLocations();
                        _fetchActive();
                      },
                      onDelete: (id) {
                        if (id == 'gps') return; // Primary GPS location stays pinned
                        setState(() {
                          _locations = _locations.where((l) => l.id != id).toList();
                          if (_activeId == id && _locations.isNotEmpty) {
                            _activeId = _locations.first.id;
                          }
                        });
                        _saveLocations();
                      },
                    )
                  : activeLoc == null
                      ? _buildLocationPrompt(palette)
                      : OverviewTab(
                          palette: palette,
                          location: activeLoc,
                          snapshot: activeSnap,
                          isLoading: _loading,
                          onOpenLocations: () {
                            setState(() => _showingLocations = true);
                            _lazyWarmLocations();
                          },
                          onRefresh: () async {
                            if (activeLoc.id == 'gps') {
                              await _useCurrentGps(silent: true);
                            } else {
                              await _fetchActive();
                            }
                          },
                        ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLocationPrompt(AtmosphericPalette p) {
    if (!_gpsDeniedNoLocations) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(color: p.accent, strokeWidth: 2.2),
            const SizedBox(height: 16),
            Text(
              'Obtendo sua localização…',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 15,
                fontWeight: FontWeight.w500,
                color: p.textSecondary,
              ),
            ),
          ],
        ),
      );
    }

    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            UiIcon('map-pin', size: 40, color: p.accent),
            const SizedBox(height: 14),
            Text(
              'Ative sua localização',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 22,
                fontWeight: FontWeight.w600,
                color: p.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'O Weather Clear usa seu GPS para mostrar a previsão exata do seu bairro e alertas do seu estado.',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 13.5,
                height: 1.45,
                color: p.textSecondary,
              ),
            ),
            const SizedBox(height: 22),
            SizedBox(
              width: double.infinity,
              child: GestureDetector(
                onTap: () => _useCurrentGps(silent: false),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  decoration: BoxDecoration(
                    color: p.accent,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Center(
                    child: Text(
                      _detectingGps ? 'Localizando…' : 'Permitir localização (GPS)',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w700,
                        color: p.accentInk,
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            TextButton(
              onPressed: () => setState(() => _showingLocations = true),
              child: Text(
                'Ou buscar cidade manualmente',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: p.textSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
