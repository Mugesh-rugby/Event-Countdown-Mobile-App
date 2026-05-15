import 'package:flutter/material.dart';
import 'package:event_countdown/models/event_model.dart';
import 'package:event_countdown/services/event_service.dart';
import 'package:event_countdown/services/calendar_service.dart';

class CalendarSyncScreen extends StatefulWidget {
  const CalendarSyncScreen({super.key});

  @override
  State<CalendarSyncScreen> createState() => _CalendarSyncScreenState();
}

class _CalendarSyncScreenState extends State<CalendarSyncScreen> {
  final EventService _eventService = EventService();
  final CalendarService _calendarService = CalendarService();

  late final Stream<List<EventModel>> _eventsStream;

  @override
  void initState() {
    super.initState();
    _eventsStream = _eventService.getEvents();
  }

  Future<void> _syncEvent(EventModel event) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      await _calendarService.addEventToCalendar(event);

      final updated = event.copyWith(isSynced: true);
      await _eventService.updateEvent(updated);

      if (mounted) Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Synced to Google Calendar ✅"),
          backgroundColor: Colors.green,
        ),
      );
    } catch (e) {
      if (mounted) Navigator.pop(context);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text("Sync failed ❌"),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Sync Events"),
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<EventModel>>(
        stream: _eventsStream,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final now = DateTime.now();

          final events = snapshot.data!
              .where((e) => e.dateTime.isAfter(now))
              .toList();

          if (events.isEmpty) {
            return const Center(
              child: Text("No events available"),
            );
          }

          return ListView.builder(
            itemCount: events.length,
            itemBuilder: (_, i) {
              final event = events[i];

              return ListTile(
                title: Text(event.title),
                subtitle: Text(event.category),
                trailing: event.isSynced
                    ? const Icon(Icons.check_circle, color: Colors.green)
                    : ElevatedButton(
                  onPressed: () => _syncEvent(event),
                  child: const Text("Sync"),
                ),
              );
            },
          );
        },
      ),
    );
  }
}