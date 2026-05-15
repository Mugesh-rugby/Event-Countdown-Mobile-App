import 'package:flutter/material.dart';
import 'package:event_countdown/models/event_model.dart';
import 'package:event_countdown/services/event_service.dart';
import 'package:event_countdown/widgets/event_card.dart';

class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final EventService eventService = EventService();

    return Scaffold(
      appBar: AppBar(
        title: const Text("Past Events"),
        backgroundColor: const Color(0xFF0F766E),
        foregroundColor: Colors.white,
      ),
      body: StreamBuilder<List<EventModel>>(
        stream: eventService.getEvents(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(
              child: CircularProgressIndicator(),
            );
          }

          final now = DateTime.now();
          final past = snapshot.data!
              .where((e) => !e.dateTime.isAfter(now))
              .toList();

          if (past.isEmpty) {
            return const Center(
              child: Text("No past events"),
            );
          }

          return ListView.builder(
            itemCount: past.length,
            itemBuilder: (_, i) {
              return EventCard(event: past[i]);
            },
          );
        },
      ),
    );
  }
}