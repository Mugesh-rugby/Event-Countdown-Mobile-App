import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;
import 'package:timezone/data/latest.dart' as tzData;
import 'package:event_countdown/models/event_model.dart';

class NotificationService {
  static final NotificationService _instance =
  NotificationService._internal();
  factory NotificationService() => _instance;
  NotificationService._internal();

  final FlutterLocalNotificationsPlugin _plugin =
  FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> init() async {
    if (_initialized) return;

    tzData.initializeTimeZones();

    const androidSettings =
    AndroidInitializationSettings('@mipmap/ic_launcher');

    const iosSettings = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    const initSettings = InitializationSettings(
      android: androidSettings,
      iOS: iosSettings,
    );



    final androidPlugin =
    _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();

    await androidPlugin?.requestNotificationsPermission();

    _initialized = true;
  }

  Future<void> scheduleEventNotifications(EventModel event) async {
    if (!event.notificationsEnabled) return;

    for (final minutes in event.reminderMinutes) {
      final reminderTime =
      event.dateTime.subtract(Duration(minutes: minutes));

      if (reminderTime.isBefore(DateTime.now())) continue;

      final tzTime =
      tz.TZDateTime.from(reminderTime, tz.local);

      final notifId =
      '${event.id}_$minutes'.hashCode.abs();

      final bodyText = minutes >= 60
          ? 'Your event starts in ${minutes ~/ 60} hour(s)'
          : 'Your event starts in $minutes minute(s)';

      try {
        await _plugin.zonedSchedule(
          id: notifId,
          title: 'Reminder: ${event.title}',
          body: bodyText,
          scheduledDate: tzTime,
          notificationDetails: const NotificationDetails(
            android: AndroidNotificationDetails(
              'event_reminders',
              'Event Reminders',
              channelDescription: 'Event reminders',
              importance: Importance.high,
              priority: Priority.high,
              playSound: true,
              enableVibration: true,
            ),
            iOS: DarwinNotificationDetails(
              presentAlert: true,
              presentBadge: true,
              presentSound: true,
            ),
          ),
          androidScheduleMode:
          AndroidScheduleMode.inexactAllowWhileIdle,
        );
      } catch (e) {
        print('Notification scheduling skipped: $e');
      }
    }
  }

  Future<void> cancelEventNotifications(
      String eventId,
      List<int> reminderMinutes,
      ) async {
    for (final minutes in reminderMinutes) {
      final id = '${eventId}_$minutes'.hashCode.abs();
      await _plugin.cancel(id: id);
    }
  }

  Future<void> cancelAll() async {
    await _plugin.cancelAll();
  }
}