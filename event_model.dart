import 'package:cloud_firestore/cloud_firestore.dart';

class EventModel {
  final String id;
  final String title;
  final String description;
  final DateTime dateTime;
  final String category;
  final String priority;
  final bool isPrivate;
  final bool isRecurring;
  final String recurringType;
  final bool notificationsEnabled;
  final List<int> reminderMinutes;
  final bool isSynced;
  final double? latitude;
  final double? longitude;
  final String? locationName; // ✅ FIXED

  EventModel({
    required this.id,
    required this.title,
    required this.description,
    required this.dateTime,
    this.category = 'General',
    this.priority = 'Medium',
    this.isPrivate = false,
    this.isRecurring = false,
    this.recurringType = 'none',
    this.notificationsEnabled = true,
    this.reminderMinutes = const [1440, 60],
    this.isSynced = false,
    this.latitude,
    this.longitude,
    this.locationName, // ✅ ADDED
  });

  Map<String, dynamic> toMap() {
    return {
      'title': title,
      'description': description,
      'dateTime': Timestamp.fromDate(dateTime),
      'category': category,
      'priority': priority,
      'isPrivate': isPrivate,
      'isRecurring': isRecurring,
      'recurringType': recurringType,
      'notificationsEnabled': notificationsEnabled,
      'reminderMinutes': reminderMinutes,
      'isSynced': isSynced,
      'latitude': latitude,
      'longitude': longitude,
      'locationName': locationName, // ✅ SAVE
    };
  }

  factory EventModel.fromFirestore(
      DocumentSnapshot<Map<String, dynamic>> doc) {
    final data = doc.data()!;

    return EventModel(
      id: doc.id,
      title: data['title'] ?? '',
      description: data['description'] ?? '',
      dateTime: (data['dateTime'] as Timestamp).toDate(),
      category: data['category'] ?? 'General',
      priority: data['priority'] ?? 'Medium',
      isPrivate: data['isPrivate'] ?? false,
      isRecurring: data['isRecurring'] ?? false,
      recurringType: data['recurringType'] ?? 'none',
      notificationsEnabled: data['notificationsEnabled'] ?? true,
      reminderMinutes: data['reminderMinutes'] != null
          ? List<int>.from(data['reminderMinutes'])
          : const [1440, 60],
      isSynced: data['isSynced'] ?? false,
      latitude: (data['latitude'] as num?)?.toDouble(),
      longitude: (data['longitude'] as num?)?.toDouble(),
      locationName: data['locationName'], // ✅ LOAD
    );
  }

  EventModel copyWith({
    String? id,
    String? title,
    String? description,
    DateTime? dateTime,
    String? category,
    String? priority,
    bool? isPrivate,
    bool? isRecurring,
    String? recurringType,
    bool? notificationsEnabled,
    List<int>? reminderMinutes,
    bool? isSynced,
    double? latitude,
    double? longitude,
    String? locationName, // ✅ ADDED
  }) {
    return EventModel(
      id: id ?? this.id,
      title: title ?? this.title,
      description: description ?? this.description,
      dateTime: dateTime ?? this.dateTime,
      category: category ?? this.category,
      priority: priority ?? this.priority,
      isPrivate: isPrivate ?? this.isPrivate,
      isRecurring: isRecurring ?? this.isRecurring,
      recurringType: recurringType ?? this.recurringType,
      notificationsEnabled:
      notificationsEnabled ?? this.notificationsEnabled,
      reminderMinutes: reminderMinutes ?? this.reminderMinutes,
      isSynced: isSynced ?? this.isSynced,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationName: locationName ?? this.locationName, // ✅ FIXED
    );
  }
}