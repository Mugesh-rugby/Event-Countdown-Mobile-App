import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import 'package:geolocator/geolocator.dart';

// ─────────────────────────────────────────────────────────────────────────────
//  Nominatim result model
// ─────────────────────────────────────────────────────────────────────────────
class _Place {
  final String displayName;
  final double lat;
  final double lng;
  const _Place(
      {required this.displayName,
        required this.lat,
        required this.lng});
}

// ─────────────────────────────────────────────────────────────────────────────
//  LocationPickerScreen
// ─────────────────────────────────────────────────────────────────────────────
class LocationPickerScreen extends StatefulWidget {
  const LocationPickerScreen({super.key});

  @override
  State<LocationPickerScreen> createState() =>
      _LocationPickerScreenState();
}

class _LocationPickerScreenState
    extends State<LocationPickerScreen>
    with TickerProviderStateMixin {
  final MapController _mapController = MapController();
  final TextEditingController _searchCtrl =
  TextEditingController();
  final FocusNode _searchFocus = FocusNode();
  final LayerLink _layerLink = LayerLink();

  LatLng _center = const LatLng(13.0827, 80.2707);
  double _zoom = 13;
  String _address = 'Tap the map or search to select a location';
  bool _isSearching = false;
  bool _isReverseGeocoding = false;
  bool _isLocating = false;
  bool _mapMoving = false;

  List<_Place> _suggestions = [];
  Timer? _debounce;
  Timer? _reverseDebounce;

  OverlayEntry? _overlayEntry;

  late AnimationController _pinBounceCtrl;
  late Animation<double> _pinBounce;

  @override
  void initState() {
    super.initState();
    _pinBounceCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _pinBounce = Tween<double>(begin: 0, end: -12).animate(
      CurvedAnimation(
          parent: _pinBounceCtrl, curve: Curves.easeOut),
    );
    _reverseGeocode(_center);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _reverseDebounce?.cancel();
    _pinBounceCtrl.dispose();
    _removeOverlay();
    _searchCtrl.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  // ── Animated map move ──────────────────────────────────────────────────────
  late AnimationController _moveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700));

  void _animatedMove(LatLng target, double zoom) {
    final startLat = _mapController.camera.center.latitude;
    final startLng = _mapController.camera.center.longitude;
    final startZoom = _mapController.camera.zoom;

    final latT =
    Tween<double>(begin: startLat, end: target.latitude);
    final lngT =
    Tween<double>(begin: startLng, end: target.longitude);
    final zoomT =
    Tween<double>(begin: startZoom, end: zoom);

    _moveCtrl.reset();
    final curved = CurvedAnimation(
        parent: _moveCtrl, curve: Curves.easeInOutCubic);

    void listener() => _mapController.move(
        LatLng(latT.evaluate(curved), lngT.evaluate(curved)),
        zoomT.evaluate(curved));
    _moveCtrl.addListener(listener);
    _moveCtrl.forward().then((_) {
      _moveCtrl.removeListener(listener);
      setState(() => _center = target);
    });
  }

  void _changeZoom(double delta) {
    final z = (_zoom + delta).clamp(2.0, 18.0);
    setState(() => _zoom = z);
    _animatedMove(_mapController.camera.center, z);
  }

  // ── Search with debounce ───────────────────────────────────────────────────
  void _onSearchChanged(String q) {
    _debounce?.cancel();
    if (q.trim().length < 3) {
      setState(() => _suggestions = []);
      _removeOverlay();
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 500), () {
      _fetchSuggestions(q.trim());
    });
  }

  Future<void> _fetchSuggestions(String q) async {
    setState(() => _isSearching = true);
    try {
      final uri = Uri.parse(
          'https://nominatim.openstreetmap.org/search'
              '?q=${Uri.encodeComponent(q)}'
              '&format=json&limit=5&addressdetails=1');
      final res = await http.get(uri,
          headers: {'User-Agent': 'event_countdown_app'});
      if (res.statusCode == 200) {
        final data = json.decode(res.body) as List;
        final places = data
            .map((e) => _Place(
          displayName:
          (e['display_name'] as String),
          lat: double.parse(e['lat'] as String),
          lng: double.parse(e['lon'] as String),
        ))
            .toList();
        setState(() => _suggestions = places);
        if (places.isNotEmpty) _showOverlay();
      }
    } catch (_) {}
    setState(() => _isSearching = false);
  }

  void _selectSuggestion(_Place place) {
    _removeOverlay();
    _searchCtrl.text = _shortAddress(place.displayName);
    setState(() {
      _suggestions = [];
      _address = place.displayName;
      _center = LatLng(place.lat, place.lng);
    });
    _animatedMove(LatLng(place.lat, place.lng), 16);
    _searchFocus.unfocus();
  }

  // ── Reverse geocode ────────────────────────────────────────────────────────
  Future<void> _reverseGeocode(LatLng loc) async {
    setState(() => _isReverseGeocoding = true);
    try {
      final uri = Uri.parse(
          'https://nominatim.openstreetmap.org/reverse'
              '?lat=${loc.latitude}&lon=${loc.longitude}'
              '&format=json');
      final res = await http.get(uri,
          headers: {'User-Agent': 'event_countdown_app'});
      if (res.statusCode == 200) {
        final data = json.decode(res.body);
        final addr =
            data['display_name'] as String? ?? '';
        if (mounted) setState(() => _address = addr);
      }
    } catch (_) {}
    if (mounted) setState(() => _isReverseGeocoding = false);
  }

  // ── Current location ───────────────────────────────────────────────────────
  Future<void> _getCurrentLocation() async {
    setState(() => _isLocating = true);
    try {
      LocationPermission perm =
      await Geolocator.requestPermission();
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        setState(() => _isLocating = false);
        return;
      }
      final pos = await Geolocator.getCurrentPosition();
      final ll = LatLng(pos.latitude, pos.longitude);
      setState(() => _center = ll);
      _animatedMove(ll, 16);
      await _reverseGeocode(ll);
    } catch (_) {}
    if (mounted) setState(() => _isLocating = false);
  }

  // ── Overlay for suggestions ────────────────────────────────────────────────
  void _showOverlay() {
    _removeOverlay();
    final overlay = Overlay.of(context);
    _overlayEntry = OverlayEntry(
      builder: (_) => Positioned(
        top: 110,
        left: 15,
        right: 15,
        child: CompositedTransformFollower(
          link: _layerLink,
          showWhenUnlinked: false,
          offset: const Offset(0, 56),
          child: Material(
            elevation: 8,
            borderRadius: BorderRadius.circular(16),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: _suggestions
                    .map((p) => InkWell(
                  onTap: () =>
                      _selectSuggestion(p),
                  child: Padding(
                    padding: const EdgeInsets
                        .symmetric(
                        horizontal: 16,
                        vertical: 12),
                    child: Row(
                      children: [
                        const Icon(
                            Icons.location_on,
                            size: 18,
                            color:
                            Color(0xFF0F766E)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            _shortAddress(
                                p.displayName),
                            style: const TextStyle(
                                fontSize: 13,
                                height: 1.35),
                            maxLines: 2,
                            overflow: TextOverflow
                                .ellipsis,
                          ),
                        ),
                      ],
                    ),
                  ),
                ))
                    .toList(),
              ),
            ),
          ),
        ),
      ),
    );
    overlay.insert(_overlayEntry!);
  }

  void _removeOverlay() {
    _overlayEntry?.remove();
    _overlayEntry = null;
  }

  String _shortAddress(String full) {
    final parts = full.split(',');
    return parts.take(3).join(',').trim();
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(children: [
        // ── Map ──────────────────────────────────────────────────────────────
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: _center,
            initialZoom: _zoom,
            onTap: (_, point) {
              setState(() => _center = point);
              _reverseDebounce?.cancel();
              _reverseDebounce = Timer(
                  const Duration(milliseconds: 600),
                      () => _reverseGeocode(point));
            },
            onMapEvent: (event) {
              if (event is MapEventMoveStart) {
                setState(() => _mapMoving = true);
                _pinBounceCtrl.forward();
              } else if (event is MapEventMoveEnd) {
                setState(() {
                  _mapMoving = false;
                  _center =
                      _mapController.camera.center;
                });
                _pinBounceCtrl.reverse();
                _reverseDebounce?.cancel();
                _reverseDebounce = Timer(
                    const Duration(milliseconds: 600),
                        () => _reverseGeocode(_center));
              }
            },
          ),
          children: [
            TileLayer(
              urlTemplate:
              'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName:
              'com.example.event_countdown',
              retinaMode:
              MediaQuery.of(context).devicePixelRatio >
                  1,
            ),
          ],
        ),

        // ── Draggable center pin ──────────────────────────────────────────────
        Center(
          child: AnimatedBuilder(
            animation: _pinBounceCtrl,
            builder: (_, __) => Transform.translate(
              offset:
              Offset(0, _pinBounce.value - 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F766E),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0F766E)
                              .withOpacity(0.4),
                          blurRadius: 14,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                    child: const Icon(
                        Icons.location_on_rounded,
                        color: Colors.white,
                        size: 26),
                  ),
                  // shadow dot
                  AnimatedContainer(
                    duration:
                    const Duration(milliseconds: 200),
                    width: _mapMoving ? 8 : 14,
                    height: _mapMoving ? 4 : 6,
                    decoration: BoxDecoration(
                      color:
                      Colors.black.withOpacity(0.2),
                      borderRadius:
                      BorderRadius.circular(10),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ── Search bar ────────────────────────────────────────────────────────
        Positioned(
          top: 50,
          left: 14,
          right: 14,
          child: CompositedTransformTarget(
            link: _layerLink,
            child: Material(
              elevation: 8,
              borderRadius: BorderRadius.circular(30),
              shadowColor:
              Colors.black.withOpacity(0.15),
              child: TextField(
                controller: _searchCtrl,
                focusNode: _searchFocus,
                onChanged: _onSearchChanged,
                onSubmitted: (q) {
                  if (q.trim().isNotEmpty) {
                    _fetchSuggestions(q.trim());
                  }
                },
                decoration: InputDecoration(
                  hintText:
                  'Search address, area, city…',
                  hintStyle: TextStyle(
                      color: Colors.grey.shade400,
                      fontSize: 14),
                  prefixIcon: const Icon(
                      Icons.search_rounded,
                      color: Color(0xFF0F766E)),
                  suffixIcon: _isSearching
                      ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: Padding(
                      padding:
                      EdgeInsets.all(12.0),
                      child:
                      CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF0F766E),
                      ),
                    ),
                  )
                      : _searchCtrl.text.isNotEmpty
                      ? IconButton(
                      icon: const Icon(
                          Icons.clear_rounded),
                      onPressed: () {
                        _searchCtrl.clear();
                        _removeOverlay();
                        setState(() =>
                        _suggestions = []);
                      })
                      : null,
                  border: OutlineInputBorder(
                    borderRadius:
                    BorderRadius.circular(30),
                    borderSide: BorderSide.none,
                  ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                  const EdgeInsets.symmetric(
                      horizontal: 18, vertical: 14),
                ),
              ),
            ),
          ),
        ),

        // ── Zoom & locate controls ────────────────────────────────────────────
        Positioned(
          right: 14,
          bottom: 155,
          child: Column(
            children: [
              _MapBtn(
                  icon: Icons.add_rounded,
                  onTap: () => _changeZoom(1)),
              const SizedBox(height: 10),
              _MapBtn(
                  icon: Icons.remove_rounded,
                  onTap: () => _changeZoom(-1)),
              const SizedBox(height: 10),
              _MapBtn(
                icon: Icons.my_location_rounded,
                color: const Color(0xFF0F766E),
                iconColor: Colors.white,
                isLoading: _isLocating,
                onTap: _getCurrentLocation,
              ),
            ],
          ),
        ),

        // ── Address card ──────────────────────────────────────────────────────
        Positioned(
          bottom: 90,
          left: 14,
          right: 14,
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 300),
            child: Container(
              key: ValueKey(_address),
              padding: const EdgeInsets.symmetric(
                  horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 16,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0F766E)
                          .withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                        Icons.location_on_rounded,
                        color: Color(0xFF0F766E),
                        size: 18),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _isReverseGeocoding
                        ? const LinearProgressIndicator(
                      color: Color(0xFF0F766E),
                      backgroundColor:
                      Color(0xFFE0F2F1),
                    )
                        : Text(
                      _address,
                      style: const TextStyle(
                          fontSize: 13,
                          height: 1.4,
                          color:
                          Color(0xFF1F2937)),
                      maxLines: 2,
                      overflow:
                      TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),

        // ── Confirm button ────────────────────────────────────────────────────
        Positioned(
          bottom: 22,
          left: 14,
          right: 14,
          child: SizedBox(
            height: 54,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context, {
                  'lat': _center.latitude,
                  'lng': _center.longitude,
                  'address': _address,
                });
              },
              style: ElevatedButton.styleFrom(
                backgroundColor:
                const Color(0xFF0F766E),
                foregroundColor: Colors.white,
                elevation: 4,
                shadowColor: const Color(0xFF0F766E)
                    .withOpacity(0.4),
                shape: RoundedRectangleBorder(
                  borderRadius:
                  BorderRadius.circular(18),
                ),
              ),
              child: const Text(
                'Confirm Location',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.3,
                ),
              ),
            ),
          ),
        ),
      ]),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Reusable map button
// ─────────────────────────────────────────────────────────────────────────────
class _MapBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final Color iconColor;
  final bool isLoading;

  const _MapBtn({
    required this.icon,
    required this.onTap,
    this.color = Colors.white,
    this.iconColor = const Color(0xFF0F766E),
    this.isLoading = false,
  });

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.13),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: isLoading
          ? Padding(
        padding: const EdgeInsets.all(12),
        child: CircularProgressIndicator(
          strokeWidth: 2,
          color: iconColor,
        ),
      )
          : Icon(icon, color: iconColor, size: 22),
    ),
  );
}