import 'package:flutter/material.dart';
import 'package:event_countdown/models/event_model.dart';
import 'package:event_countdown/services/event_service.dart';

class PriorityScreen extends StatefulWidget {
  const PriorityScreen({super.key});

  @override
  State<PriorityScreen> createState() => _PriorityScreenState();
}

class _PriorityScreenState extends State<PriorityScreen>
    with SingleTickerProviderStateMixin {
  final EventService _eventService = EventService();
  late TabController _tabController;
  late Stream<List<EventModel>> _eventsStream;

  final List<String> _priorities = ['High', 'Medium', 'Low'];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _eventsStream = _eventService.getEvents();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  List<EventModel> _filterByPriority(
      List<EventModel> events, String priority) {
    return events.where((e) => e.priority == priority).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F766E),
        title: const Text(
          "Priority Events",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
          ),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: Colors.white,
          labelColor: Colors.white,          // 🔥 selected tab text
          unselectedLabelColor: Colors.white70, // 🔥 unselected tab text
          tabs: const [
            Tab(text: "High"),
            Tab(text: "Medium"),
            Tab(text: "Low"),
          ],
        ),
      ),
      body: StreamBuilder<List<EventModel>>(
        stream: _eventsStream,
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final events = snapshot.data!;

          return TabBarView(
            controller: _tabController,
            children: _priorities.map((priority) {
              final filtered = _filterByPriority(events, priority);

              if (filtered.isEmpty) {
                return Center(
                  child: Text("No $priority priority events"),
                );
              }

              return ListView.builder(
                itemCount: filtered.length,
                itemBuilder: (_, i) {
                  final EventModel event = filtered[i];

                  return Card(
                    margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16)),
                    elevation: 3,
                    child: ListTile(
                      contentPadding: const EdgeInsets.all(16),
                      title: Text(
                        event.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(event.category),
                          const SizedBox(height: 4),
                          Text(
                            "${event.dateTime.day}/${event.dateTime.month}/${event.dateTime.year}",
                            style: const TextStyle(fontSize: 12),
                          ),
                          if (event.locationName != null)
                            Text(
                              event.locationName!,
                              style: const TextStyle(fontSize: 12),
                            ),
                        ],
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: priority == "High"
                              ? Colors.red.withOpacity(0.15)
                              : priority == "Medium"
                              ? Colors.orange.withOpacity(0.15)
                              : Colors.green.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          event.priority,
                          style: TextStyle(
                            color: priority == "High"
                                ? Colors.red
                                : priority == "Medium"
                                ? Colors.orange
                                : Colors.green,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              );            }).toList(),
          );
        },
      ),
    );
  }
}