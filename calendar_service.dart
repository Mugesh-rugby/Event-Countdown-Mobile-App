import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/calendar/v3.dart' as gcal;
import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:event_countdown/models/event_model.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class CalendarService {
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    scopes: [gcal.CalendarApi.calendarScope],
  );

  Future<void> addEventToCalendar(EventModel event) async {
    final GoogleSignInAccount? account =
    await _googleSignIn.signIn();

    if (account == null) {
      throw Exception("User cancelled Google Sign-In");
    }

    final authClient = await _googleSignIn.authenticatedClient();

    if (authClient == null) {
      throw Exception("Authentication failed");
    }

    final calendarApi = gcal.CalendarApi(authClient);

    final googleEvent = gcal.Event()
      ..summary = event.title
      ..description = event.description
      ..start = gcal.EventDateTime(
        dateTime: event.dateTime,
        timeZone: "Asia/Kolkata",
      )
      ..end = gcal.EventDateTime(
        dateTime: event.dateTime.add(const Duration(hours: 1)),
        timeZone: "Asia/Kolkata",
      );

    // 🔥 INSERT EVENT TO GOOGLE
    await calendarApi.events.insert(googleEvent, "primary");

    // ✅ AFTER SUCCESS — UPDATE FIRESTORE
    await FirebaseFirestore.instance
        .collection('events')
        .doc(event.id)
        .update({
      'isSynced': true,
    });
  }
}