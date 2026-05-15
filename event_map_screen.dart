import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:geolocator/geolocator.dart';
import 'package:event_countdown/models/event_model.dart';
import 'package:event_countdown/services/event_service.dart';

// ─── Tile URLs ────────────────────────────────────────────────────────────────
const _lightTile = 'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
const _darkTile =
    'https://tiles.stadiamaps.com/tiles/alidade_smooth_dark/{z}/{x}/{y}.png';

// ─── Priority colour helper ───────────────────────────────────────────────────
Color _priorityColor(String? priority) {
  switch (priority?.toLowerCase()) {
    case 'high':
      return const Color(0xFFEF4444);
    case 'medium':
      return const Color(0xFFF97316);
    default:
      return const Color(0xFF22C55E);
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  EventMapScreen
// ─────────────────────────────────────────────────────────────────────────────
class EventMapScreen extends StatefulWidget {
  const EventMapScreen({super.key});

  @override
  State<EventMapScreen> createState() => _EventMapScreenState();
}

class _EventMapScreenState extends State<EventMapScreen>
    with TickerProviderStateMixin {
  final EventService _eventService = EventService();
  final MapController _mapController = MapController();

  bool _darkMode = false;
  double _zoom = 13;
  final LatLng _defaultCenter = const LatLng(13.0827, 80.2707);

  late AnimationController _moveCtrl;

  @override
  void initState() {
    super.initState();
    _moveCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
  }

  @override
  void dispose() {
    _moveCtrl.dispose();
    super.dispose();
  }

  // ── Smooth animated move ───────────────────────────────────────────────────
  void _animatedMove(LatLng target, double zoom) {
    final startLat = _mapController.camera.center.latitude;
    final startLng = _mapController.camera.center.longitude;
    final startZoom = _mapController.camera.zoom;

    final latT = Tween<double>(begin: startLat, end: target.latitude);
    final lngT = Tween<double>(begin: startLng, end: target.longitude);
    final zoomT = Tween<double>(begin: startZoom, end: zoom);

    _moveCtrl.reset();
    final curved =
    CurvedAnimation(parent: _moveCtrl, curve: Curves.easeInOutCubic);

    void listener() =>
        _mapController.move(LatLng(latT.evaluate(curved), lngT.evaluate(curved)),
            zoomT.evaluate(curved));
    _moveCtrl.addListener(listener);
    _moveCtrl.forward().then((_) => _moveCtrl.removeListener(listener));
  }

  void _changeZoom(double delta) {
    final z = (_zoom + delta).clamp(2.0, 18.0);
    setState(() => _zoom = z);
    _animatedMove(_mapController.camera.center, z);
  }

  Future<void> _locateMe() async {
    try {
      LocationPermission perm = await Geolocator.requestPermission();
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) return;
      final pos = await Geolocator.getCurrentPosition();
      _animatedMove(LatLng(pos.latitude, pos.longitude), 15);
    } catch (_) {}
  }

  // ── Build ──────────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      extendBodyBehindAppBar: true,
      appBar: _buildAppBar(),
      body: StreamBuilder<List<EventModel>>(
        stream: _eventService.getEvents(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child:
              CircularProgressIndicator(color: Color(0xFF0F766E)),
            );
          }

          final events = snapshot.data!
              .where((e) => e.latitude != null && e.longitude != null)
              .toList();

          // Auto-center single event
          if (events.length == 1) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _animatedMove(
                  LatLng(events[0].latitude!, events[0].longitude!), 15);
            });
          }

          final markers = events
              .map((e) => Marker(
            width: 64,
            height: 64,
            point: LatLng(e.latitude!, e.longitude!),
            child: _PulsingMarker(
              color: _priorityColor(e.priority),
              onTap: () {
                _animatedMove(
                    LatLng(e.latitude!, e.longitude!), 15);
                _showEventSheet(e);
              },
            ),
          ))
              .toList();

          return FlutterMap(
            mapController: _mapController,
            options: MapOptions(
              initialCenter: _defaultCenter,
              initialZoom: _zoom,
            ),
            children: [
              TileLayer(
                urlTemplate:
                _darkMode ? _darkTile : _lightTile,
                userAgentPackageName:
                'com.example.event_countdown',
                retinaMode:
                MediaQuery.of(context).devicePixelRatio > 1,
              ),
              MarkerLayer(markers: markers),
            ],
          );
        },
      ),
      floatingActionButton: _buildFABs(),
    );
  }

  // ── AppBar ────────────────────────────────────────────────────────────────
  PreferredSizeWidget _buildAppBar() => AppBar(
    backgroundColor: Colors.transparent,
    elevation: 0,
    flexibleSpace: Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF0F766E).withOpacity(0.95),
            const Color(0xFF134E4A).withOpacity(0.85),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
    ),
    title: const Text(
      'Event Map',
      style: TextStyle(
        color: Colors.white,
        fontWeight: FontWeight.w700,
        fontSize: 18,
        letterSpacing: 0.5,
      ),
    ),
    actions: [
      _GlassIconBtn(
        icon: _darkMode
            ? Icons.wb_sunny_rounded
            : Icons.nightlight_round,
        onTap: () => setState(() => _darkMode = !_darkMode),
      ),
      const SizedBox(width: 10),
    ],
  );

  // ── FABs ──────────────────────────────────────────────────────────────────
  Widget _buildFABs() => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _CircleFAB(
            icon: Icons.add_rounded, onTap: () => _changeZoom(1)),
        const SizedBox(height: 10),
        _CircleFAB(
            icon: Icons.remove_rounded,
            onTap: () => _changeZoom(-1)),
        const SizedBox(height: 10),
        _CircleFAB(
          icon: Icons.my_location_rounded,
          color: const Color(0xFF0F766E),
          iconColor: Colors.white,
          onTap: _locateMe,
        ),
      ],
    ),
  );

  // ── Bottom Sheet ──────────────────────────────────────────────────────────
  void _showEventSheet(EventModel event) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => _EventBottomSheet(event: event),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
//  Pulsing Animated Marker
// ─────────────────────────────────────────────────────────────────────────────
class _PulsingMarker extends StatefulWidget {
  final Color color;
  final VoidCallback onTap;
  const _PulsingMarker(
      {required this.color, required this.onTap});

  @override
  State<_PulsingMarker> createState() => _PulsingMarkerState();
}

class _PulsingMarkerState extends State<_PulsingMarker>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _scale;
  late Animation<double> _opacity;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this,
        duration: const Duration(milliseconds: 1500))
      ..repeat();
    _scale =
        Tween<double>(begin: 0.55, end: 1.5).animate(
          CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
        );
    _opacity =
        Tween<double>(begin: 0.7, end: 0.0).animate(
          CurvedAnimation(parent: _ctrl, curve: Curves.easeOut),
        );
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: widget.onTap,
    child: Stack(
      alignment: Alignment.center,
      children: [
        // pulse ring
        AnimatedBuilder(
          animation: _ctrl,
          builder: (_, __) => Transform.scale(
            scale: _scale.value,
            child: Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: widget.color
                    .withOpacity(_opacity.value),
              ),
            ),
          ),
        ),
        // solid dot
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: widget.color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: widget.color.withOpacity(0.45),
                blurRadius: 12,
                spreadRadius: 2,
              ),
            ],
          ),
          child: const Icon(Icons.event_rounded,
              color: Colors.white, size: 22),
        ),
      ],
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  Event Bottom Sheet
// ─────────────────────────────────────────────────────────────────────────────
class _EventBottomSheet extends StatelessWidget {
  final EventModel event;
  const _EventBottomSheet({required this.event});

  @override
  Widget build(BuildContext context) {
    final color = _priorityColor(event.priority);
    final isDark =
        Theme.of(context).brightness == Brightness.dark;

    return Container(
      margin: const EdgeInsets.fromLTRB(10, 0, 10, 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.22),
            blurRadius: 30,
            offset: const Offset(0, -6),
          ),
        ],
      ),
      child: Padding(
        padding:
        const EdgeInsets.fromLTRB(22, 14, 22, 30),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // drag handle
            Center(
              child: Container(
                width: 44,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(height: 18),

            // badges
            Wrap(
              spacing: 8,
              children: [
                _Badge(
                    label: (event.priority ?? 'LOW')
                        .toUpperCase(),
                    color: color),
                if (event.category != null)
                  _Badge(
                      label: event.category!,
                      color: const Color(0xFF0F766E)),
              ],
            ),
            const SizedBox(height: 12),

            Text(event.title,
                style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    height: 1.2)),
            const SizedBox(height: 8),

            Text(event.description,
                style: TextStyle(
                    fontSize: 14,
                    color: Colors.grey.shade600,
                    height: 1.55)),

            if (event.locationName != null) ...[
              const SizedBox(height: 12),
              Row(children: [
                Icon(Icons.location_on_rounded,
                    size: 15, color: color),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(event.locationName!,
                      style: TextStyle(
                          fontSize: 13,
                          color: Colors.grey.shade600)),
                ),
              ]),
            ],

            const SizedBox(height: 18),

            // countdown card
            Container(
              padding: const EdgeInsets.symmetric(
                  vertical: 14, horizontal: 20),
              decoration: BoxDecoration(
                gradient: LinearGradient(colors: [
                  const Color(0xFF0F766E).withOpacity(0.08),
                  const Color(0xFF134E4A).withOpacity(0.04),
                ]),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: const Color(0xFF0F766E)
                        .withOpacity(0.2)),
              ),
              child: Row(
                mainAxisAlignment:
                MainAxisAlignment.center,
                children: [
                  const Icon(Icons.timer_rounded,
                      size: 18,
                      color: Color(0xFF0F766E)),
                  const SizedBox(width: 8),
                  _MapCountdown(
                      eventDate: event.dateTime),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  final String label;
  final Color color;
  const _Badge({required this.label, required this.color});

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(
        horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withOpacity(0.1),
      borderRadius: BorderRadius.circular(20),
      border:
      Border.all(color: color.withOpacity(0.35)),
    ),
    child: Text(label,
        style: TextStyle(
            color: color,
            fontSize: 11,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6)),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  Shared small widgets
// ─────────────────────────────────────────────────────────────────────────────
class _GlassIconBtn extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  const _GlassIconBtn(
      {required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) => GestureDetector(
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Icon(icon, color: Colors.white, size: 20),
    ),
  );
}

class _CircleFAB extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final Color color;
  final Color iconColor;
  const _CircleFAB({
    required this.icon,
    required this.onTap,
    this.color = Colors.white,
    this.iconColor = const Color(0xFF0F766E),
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
            color: Colors.black.withOpacity(0.14),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Icon(icon, color: iconColor, size: 22),
    ),
  );
}

// ─────────────────────────────────────────────────────────────────────────────
//  Live Countdown Timer
// ─────────────────────────────────────────────────────────────────────────────
class _MapCountdown extends StatefulWidget {
  final DateTime eventDate;
  const _MapCountdown({required this.eventDate});

  @override
  State<_MapCountdown> createState() =>
      _MapCountdownState();
}

class _MapCountdownState extends State<_MapCountdown> {
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining =
        widget.eventDate.difference(DateTime.now());
    _timer = Timer.periodic(const Duration(seconds: 1),
            (_) {
          if (mounted) {
            setState(() {
              _remaining =
                  widget.eventDate.difference(DateTime.now());
            });
          }
        });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_remaining.isNegative) {
      return const Text('Event Started 🎉',
          style: TextStyle(
              fontWeight: FontWeight.bold,
              color: Color(0xFFEF4444),
              fontSize: 15));
    }
    final d = _remaining.inDays;
    final h = _remaining.inHours % 24;
    final m = _remaining.inMinutes % 60;
    final s = _remaining.inSeconds % 60;

    return Text(
      '${d}d  ${h}h  ${m}m  ${s}s',
      style: const TextStyle(
        fontWeight: FontWeight.w700,
        color: Color(0xFF0F766E),
        fontSize: 16,
        letterSpacing: 1.1,
      ),
    );
  }
}