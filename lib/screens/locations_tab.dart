import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../models/weather_models.dart';
import '../services/weather_service.dart';
import '../theme/atmospheric_theme.dart';
import '../widgets/asymmetric_location_card.dart';
import '../widgets/ui_icon.dart';

class LocationsTab extends StatefulWidget {
  const LocationsTab({
    super.key,
    required this.palette,
    required this.locations,
    required this.activeId,
    required this.cache,
    required this.service,
    required this.detectingGps,
    required this.onUseGps,
    required this.onBack,
    required this.onSelect,
    required this.onAdd,
    required this.onDelete,
  });

  final AtmosphericPalette palette;
  final List<SavedLocation> locations;
  final String activeId;
  final Map<String, WeatherSnapshot> cache;
  final WeatherService service;
  final bool detectingGps;
  final VoidCallback onUseGps;
  final VoidCallback onBack;
  final ValueChanged<String> onSelect;
  final ValueChanged<SavedLocation> onAdd;
  final ValueChanged<String> onDelete;

  @override
  State<LocationsTab> createState() => _LocationsTabState();
}

class _LocationsTabState extends State<LocationsTab> {
  final TextEditingController _controller = TextEditingController();
  List<SavedLocation> _results = [];
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onSearchChanged(String q) {
    _debounce?.cancel();
    if (q.trim().length < 2) {
      setState(() => _results = []);
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 350), () async {
      final matches = await widget.service.searchCities(q);
      if (!mounted) return;
      setState(() => _results = matches);
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette;

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 40),
      children: [
        Row(
          children: [
            GestureDetector(
              onTap: widget.onBack,
              child: Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: p.surfaceStrong,
                  shape: BoxShape.circle,
                  border: Border.all(color: p.borderSubtle),
                ),
                child: Center(
                  child: Transform.flip(
                    flipX: true,
                    child: UiIcon('chevron-right', size: 18, color: p.textPrimary),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Text(
              'Locais',
              style: GoogleFonts.spaceGrotesk(
                fontSize: 26,
                fontWeight: FontWeight.w500,
                color: p.textPrimary,
              ),
            ),
            const Spacer(),
            GestureDetector(
              onTap: widget.detectingGps ? null : widget.onUseGps,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: p.accent.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: p.accent.withValues(alpha: 0.45)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    UiIcon('map-pin', size: 14, color: p.accent),
                    const SizedBox(width: 5),
                    Text(
                      widget.detectingGps ? 'Localizando…' : 'Usar GPS',
                      style: GoogleFonts.spaceGrotesk(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: p.accent,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _controller,
          onChanged: _onSearchChanged,
          style: GoogleFonts.plusJakartaSans(fontSize: 14, color: p.textPrimary),
          decoration: InputDecoration(
            hintText: 'Buscar cidade ou bairro…',
            hintStyle: GoogleFonts.plusJakartaSans(fontSize: 13.5, color: p.textMuted),
            prefixIcon: Padding(
              padding: const EdgeInsets.all(13),
              child: UiIcon('search', size: 17, color: p.textMuted),
            ),
            filled: true,
            fillColor: p.surfaceStrong,
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: p.borderSubtle),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: p.borderSubtle),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(18),
              borderSide: BorderSide(color: p.accent),
            ),
          ),
        ),
        if (_results.isNotEmpty) ...[
          const SizedBox(height: 10),
          Container(
            decoration: BoxDecoration(
              color: p.surfaceStrong,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: p.borderSubtle),
            ),
            child: Column(
              children: _results.map((loc) {
                return ListTile(
                  dense: true,
                  title: Text(
                    loc.displayName,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: p.textPrimary,
                    ),
                  ),
                  trailing: UiIcon('plus', size: 17, color: p.accent),
                  onTap: () {
                    widget.onAdd(loc);
                    _controller.clear();
                    setState(() => _results = []);
                  },
                );
              }).toList(),
            ),
          ),
        ],
        const SizedBox(height: 24),
        ...widget.locations.map((loc) {
          return Padding(
            padding: const EdgeInsets.only(bottom: 20),
            child: AsymmetricLocationCard(
              palette: p,
              location: loc,
              snapshot: widget.cache[loc.id],
              isActive: loc.id == widget.activeId,
              canDelete: loc.id != 'gps' && widget.locations.length > 1,
              onTap: () => widget.onSelect(loc.id),
              onDelete: () => widget.onDelete(loc.id),
            ),
          );
        }),
      ],
    );
  }
}
