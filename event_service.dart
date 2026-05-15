import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:event_countdown/models/event_model.dart';
import 'package:event_countdown/services/notification_service.dart';

class EventService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final NotificationService _notifService = NotificationService();

  String get _uid {
    final user = _auth.currentUser;
    if (user == null) {
      throw Exception("User not logged in");
    }
    return user.uid;
  }

  CollectionReference<Map<String, dynamic>> get _eventsRef =>
      _firestore
          .collection('users')
          .doc(_uid)
          .collection('events');

  // ✅ ADD EVENT
  Future<void> addEvent(EventModel event) async {
    await _eventsRef.doc(event.id).set(event.toMap());

    await _notifService.init();
    await _notifService.scheduleEventNotifications(event);
  }

  // ✅ UPDATE EVENT
  Future<void> updateEvent(EventModel event) async {
    // First cancel ALL old notifications safely
    await _notifService.cancelAll();

    // Update Firestore
    await _eventsRef.doc(event.id).update(event.toMap());

    // Schedule new reminders
    await _notifService.scheduleEventNotifications(event);
  }

  // ✅ DELETE EVENT
  Future<void> deleteEvent(EventModel event) async {
    await _eventsRef.doc(event.id).delete();

    await _notifService.cancelEventNotifications(
      event.id,
      event.reminderMinutes,
    );
  }

  // ✅ GET EVENTS
  Stream<List<EventModel>> getEvents() {
    return _eventsRef
        .orderBy('dateTime')
        .snapshots()
        .map((snapshot) {
      return snapshot.docs
          .map((doc) => EventModel.fromFirestore(doc))
          .toList();
    });
  }
}