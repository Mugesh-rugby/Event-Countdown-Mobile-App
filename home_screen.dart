import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:confetti/confetti.dart';
import 'package:event_countdown/models/event_model.dart';
import 'package:event_countdown/services/event_service.dart';
import 'package:event_countdown/services/auth_service.dart';
import 'package:event_countdown/services/share_service.dart';
import 'package:event_countdown/widgets/event_card.dart';
import 'package:event_countdown/screens/home/add_event_screen.dart';
import 'package:event_countdown/screens/auth/login_screen.dart';
import 'package:event_countdown/services/notification_service.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:event_countdown/services/remote_config_service.dart';
import 'history_screen.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:event_countdown/screens/home/calendar_sync_screen.dart';
import 'package:event_countdown/screens/home/event_map_screen.dart';
import 'package:event_countdown/screens/home/priority_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final EventService _eventService = EventService();
  final AuthService _authService = AuthService();
  late final ConfettiController _confettiController;  final String? _userEmail = FirebaseAuth.instance.currentUser?.email;
  final TextEditingController _searchController = TextEditingController();
  late final Stream<List<EventModel>> _eventsStream;
  final ScrollController _scrollController = ScrollController();

  String _searchQuery = '';
  String _filterCategory = 'All';
  bool _showSearch = false;
  EventModel? _selectedEvent;

  // Confetti guard — only trigger once per session per event
  final Set<String> _confettiFired = {};

  static const List<String> _categoryFilters = [
    'All', 'General', 'Birthday', 'Exam',
    'Meeting', 'Anniversary', 'Other',
  ];

  @override
  void initState() {
    super.initState();

    _confettiController =
        ConfettiController(duration: const Duration(seconds: 4));

    _eventsStream = _eventService.getEvents();

    checkAppVersion(); // 👈 keep this here
  }

  Future<void> checkAppVersion() async {
    final packageInfo = await PackageInfo.fromPlatform();
    final currentVersion = packageInfo.version;

    final minVersion =
        RemoteConfigService().minimumRequiredVersion;

    if (currentVersion != minVersion) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (_) => AlertDialog(
            title: const Text("Update Required"),
            content: const Text(
                "A new version is available. Please update."),
            actions: [
              TextButton(
                onPressed: () {},
                child: const Text("OK"),
              )
            ],
          ),
        );
      });
    }
  }
  @override
  void dispose() {
    _scrollController.dispose();
    _confettiController.dispose();
    super.dispose();
  }

  // ── Filtering ──────────────────────────────────────────────────────────
  List<EventModel> _applyFilters(List<EventModel> events) {
    return events.where((e) {
      final q = _searchQuery.toLowerCase();
      final matchSearch = q.isEmpty ||
          e.title.toLowerCase().contains(q) ||
          e.description.toLowerCase().contains(q) ||
          e.category.toLowerCase().contains(q);
      final matchCat =
          _filterCategory == 'All' || e.category == _filterCategory;
      return matchSearch && matchCat;
    }).toList();
  }

  // ── Confetti trigger ───────────────────────────────────────────────────
  void _maybeFireConfetti(List<EventModel> events) {
    for (final e in events) {
      if (_confettiFired.contains(e.id)) continue;
      final diff = e.dateTime.difference(DateTime.now());
      // Fire confetti when event is within 5 minutes of starting
      if (diff.inSeconds >= 0 && diff.inMinutes <= 5) {
        _confettiFired.add(e.id);
        _confettiController.play();
        break;
      }
    }
  }

  // ── Navigation ─────────────────────────────────────────────────────────
  void _logout() async {
    await _authService.logout();
    if (mounted) {
      Navigator.pushReplacement(context,
          MaterialPageRoute(builder: (_) => const LoginScreen()));
    }
  }

  void _openAdd() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => const AddEventScreen(),
      ),
    );
  }

  void _openEdit(EventModel event) => Navigator.push(context,
      MaterialPageRoute(builder: (_) => AddEventScreen(event: event)));

  // ── Delete ─────────────────────────────────────────────────────────────
  Future<void> _deleteEvent(EventModel event) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        shape:
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Delete Event'),
        content: Text('Delete "${event.title}"? This cannot be undone.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style:
            ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: const Text('Delete',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (ok == true) {
      await _eventService.deleteEvent(event);
      await NotificationService().cancelEventNotifications(
        event.id,
        event.reminderMinutes,
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: const Text('Event deleted'),
          backgroundColor: Colors.red[400],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10)),
        ));
      }
    }
  }

  // ── Share ──────────────────────────────────────────────────────────────
  void _shareEvent(EventModel event) =>
      ShareService.shareEventText(event);

  void _exportICS(EventModel event) =>
      ShareService.shareAsICS(event, context);

  // ── Build ──────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),

      body: Stack(
        children: [

          /// 🔥 MAIN CONTENT
          StreamBuilder<List<EventModel>>(
            stream: _eventsStream,
            builder: (context, snapshot) {
              if (!snapshot.hasData) {
                return const Center(
                  child: CircularProgressIndicator(),
                );
              }

              final all = snapshot.data!;
              final now = DateTime.now();

              final upcomingAll =
              all.where((e) => e.dateTime.isAfter(now)).toList();

              final upcoming = _applyFilters(upcomingAll);

              final nextEvent = _selectedEvent ??
                  (upcomingAll.isNotEmpty ? upcomingAll.first : null);

              return CustomScrollView(
                controller: _scrollController,
                physics: const BouncingScrollPhysics(),
                slivers: [

                  SliverToBoxAdapter(
                    child: _buildTopBar(),
                  ),
                  /// 🔥 HEADER (AUTO SIZE)
                  SliverToBoxAdapter(
                    child: _buildHeader(nextEvent),
                  ),

                  SliverToBoxAdapter(
                    child: _buildFeatureGrid(),
                  ),

                    /// 🔥 UPCOMING LIST
                  if (upcoming.isNotEmpty) ...[
                    _sectionHeader('Upcoming', upcoming.length),

                    SliverList(
                      delegate: SliverChildBuilderDelegate(
                            (_, i) => EventCard(
                          event: upcoming[i],
                          isNext: upcoming[i].id == nextEvent?.id,
                          onTap: () {
                            setState(() =>
                            _selectedEvent = upcoming[i]);
                          },
                          onEdit: () => _openEdit(upcoming[i]),
                          onDelete: () => _deleteEvent(upcoming[i]),
                          onShare: () => _shareEvent(upcoming[i]),
                          onExportICS: () =>
                              _exportICS(upcoming[i]),
                        ),
                        childCount: upcoming.length,
                      ),
                    ),
                  ],

                  const SliverToBoxAdapter(
                    child: SizedBox(height: 120),
                  ),
                ],
              );
            },
          ),

          /// 🔥 CONFETTI LAYER
          Align(
            alignment: Alignment.topCenter,
            child: ConfettiWidget(
              confettiController: _confettiController,
              blastDirectionality:
              BlastDirectionality.explosive,
              shouldLoop: false,
              numberOfParticles: 40,
              gravity: 0.3,
              colors: const [
                Color(0xFF0F766E),
                Color(0xFF9333EA),
                Color(0xFFEC4899),
                Color(0xFFF59E0B),
                Color(0xFF10B981),
                Colors.white,
              ],
            ),
          ),
        ],
      ),

      floatingActionButton: Column(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [
          FloatingActionButton.extended(
            heroTag: "historyBtn",
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const HistoryScreen(),
                ),
              );
            },
            backgroundColor: Colors.grey[800],
            foregroundColor: Colors.white,
            icon: const Icon(Icons.history),
            label: const Text(
              'History',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 12),
          FloatingActionButton.extended(
            heroTag: "newEventBtn",
            onPressed: _openAdd,
            backgroundColor: const Color(0xFF0F766E),
            foregroundColor: Colors.white,
            icon: const Icon(Icons.add),
            label: const Text(
              'New Event',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );

  }

  Widget _buildHeader(EventModel? nextEvent) {
    return Container(
      color: const Color(0xFF0F766E), // match top gradient color
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 10, 16, 20),
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.08),
          borderRadius: BorderRadius.circular(24),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [

            /// USER
            Row(
              children: [
                const CircleAvatar(
                  radius: 18,
                  backgroundColor: Colors.white24,
                  child: Icon(Icons.person,
                      color: Colors.white, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      const Text(
                        "Welcome back 👋",
                        style: TextStyle(
                            color: Colors.white70,
                            fontSize: 12),
                      ),
                      Text(
                        _userEmail ?? "User",
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            if (nextEvent != null) ...[
              const SizedBox(height: 18),

              const Text(
                "Next Event",
                style: TextStyle(
                  color: Colors.white60,
                  fontSize: 12,
                ),
              ),

              const SizedBox(height: 6),

              Text(
                nextEvent.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),

              const SizedBox(height: 6),

              Row(
                children: [
                  _tag(nextEvent.category),
                  const SizedBox(width: 8),
                  _tag(nextEvent.priority),
                ],
              ),

              if (nextEvent.description != "No description") ...[
                const SizedBox(height: 10),
                Text(
                  nextEvent.description,
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 13,
                  ),
                ),
              ],
              if (nextEvent.locationName != null) ...[
                const SizedBox(height: 8),
                Row(
                  children: [
                    const Icon(Icons.location_on,
                        color: Colors.white70, size: 16),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        nextEvent.locationName!,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 13,
                        ),
                      ),
                    ),
                  ],
                ),
              ],

              const SizedBox(height: 14),

              _HeaderCountdown(
                  eventDate: nextEvent.dateTime),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF0F766E),
            Color(0xFF115E59),
          ],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: 20, vertical: 12),
          child: Row(
            children: [

              /// 🔍 SEARCH MODE
              if (_showSearch)
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    autofocus: true,
                    style: const TextStyle(color: Colors.white),
                    cursorColor: Colors.white,
                    decoration: const InputDecoration(
                      hintText: "Search events...",
                      hintStyle:
                      TextStyle(color: Colors.white70),
                      border: InputBorder.none,
                    ),
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                  ),
                )

              /// NORMAL MODE
              else
                const Expanded(
                  child: Text(
                    "EventHub",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

              /// ACTION BUTTONS
              if (_showSearch)
                IconButton(
                  icon: const Icon(Icons.close,
                      color: Colors.white),
                  onPressed: () {
                    setState(() {
                      _showSearch = false;
                      _searchQuery = '';
                      _searchController.clear();
                    });
                  },
                )
              else ...[
                IconButton(
                  icon: const Icon(Icons.search,
                      color: Colors.white),
                  onPressed: () {
                    setState(() {
                      _showSearch = true;
                    });
                  },
                ),
                IconButton(
                  icon: const Icon(Icons.logout_rounded,
                      color: Colors.white),
                  onPressed: _logout,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildFeatureGrid() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: GridView.count(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        crossAxisCount: 2,
        mainAxisSpacing: 18,
        crossAxisSpacing: 18,
        childAspectRatio: 1.1,
        children: [

          _modernBox(
            icon: Icons.add_circle_outline,
            title: "Create Event",
            onTap: _openAdd,
          ),

          _modernBox(
            icon: Icons.priority_high,
            title: "Priority Events",
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const PriorityScreen(),
                ),
              );
            },
          ),

          _modernBox(
            icon: Icons.location_on_outlined,
            title: "Event Map",
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const EventMapScreen(),
                ),
              );
            },
          ),

          _modernBox(
            icon: Icons.sync,
            title: "Calendar Sync",
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const CalendarSyncScreen(),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _modernBox({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 12,
              offset: const Offset(0, 6),
            )
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 30, color: const Color(0xFF0F766E)),
            const SizedBox(height: 10),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            )
          ],
        ),
      ),
    );
  }
  Widget _featureBox({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            colors: [
              Color(0xFFFFFFFF),
              Color(0xFFF1F5F9),
            ],
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0F766E).withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(icon,
                  size: 26,
                  color: const Color(0xFF0F766E)),
            ),
            const SizedBox(height: 12),
            Text(
              title,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _tag(String text) {
    return Container(
      padding:
      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white24,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }


  // ── Section header ─────────────────────────────────────────────────────
  SliverToBoxAdapter _sectionHeader(
      String title,
      int count,
      {Color color = const Color(0xFF0F766E)}) {
    return SliverToBoxAdapter(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
        child: Row(
          children: [
            Text(title,
                style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF1F2937))),
            const SizedBox(width: 8),
            Container(
              padding: const EdgeInsets.symmetric(
                  horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('$count',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: color)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            padding: const EdgeInsets.all(28),
            decoration: BoxDecoration(
              color: const Color(0xFF0F766E).withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.event_note_outlined,
              size: 60,
              color: Color(0xFF0F766E),
            ),
          ),

          const SizedBox(height: 24),

          const Text(
            'No events yet',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.bold,
              color: Color(0xFF1F2937),
            ),
          ),

          const SizedBox(height: 8),

          const Text(
            'Tap + to add your first event',
            style: TextStyle(
              color: Colors.grey,
              fontSize: 14,
            ),
          ),
        ],
      ),
    );
  }
}

// ── Header countdown — separate widget to avoid flickering ────────────────
class _HeaderCountdown extends StatefulWidget {
  final DateTime eventDate;
  const _HeaderCountdown({required this.eventDate});

  @override
  State<_HeaderCountdown> createState() => _HeaderCountdownState();
}

class _HeaderCountdownState extends State<_HeaderCountdown> {
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.eventDate.difference(DateTime.now());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(
                () => _remaining = widget.eventDate.difference(DateTime.now()));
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
      return Container(
        padding:
        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white24,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text('Starting now!',
            style: TextStyle(color: Colors.white, fontSize: 14)),
      );
    }

    final d = _remaining.inDays.toString().padLeft(2, '0');
    final h = (_remaining.inHours % 24).toString().padLeft(2, '0');
    final m = (_remaining.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_remaining.inSeconds % 60).toString().padLeft(2, '0');

    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          _box(d, 'DAYS'),
          _sep(),
          _box(h, 'HRS'),
          _sep(),
          _box(m, 'MIN'),
          _sep(),
          _box(s, 'SEC'),
        ],
      ),
    );
  }

  Widget _box(String v, String label) => Container(
    width: 58,
    padding: const EdgeInsets.symmetric(vertical: 7),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.18),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: Colors.white30),
    ),
    child: Column(
      children: [
        Text(v,
            style: const TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                height: 1)),
        Text(label,
            style: const TextStyle(
                fontSize: 8, color: Colors.white70, letterSpacing: 1)),
      ],
    ),
  );

  Widget _sep() => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 3),
    child: Text(':',
        style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: Colors.white60)),
  );
}