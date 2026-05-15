import 'package:event_countdown/models/event_model.dart';

/// Generates a standard .ics (iCalendar) file string
/// that can be imported into Google Calendar, Apple Calendar, Outlook, etc.
class ICSExporter {
  static String generate(EventModel event) {
    final dtStart = _formatDate(event.dateTime);
    final dtEnd = _formatDate(event.dateTime.add(const Duration(hours: 1)));
    final dtStamp = _formatDate(DateTime.now());

    return 'BEGIN:VCALENDAR\r\n'
        'VERSION:2.0\r\n'
        'PRODID:-//EventHub//EventHub App//EN\r\n'
        'CALSCALE:GREGORIAN\r\n'
        'METHOD:PUBLISH\r\n'
        'BEGIN:VEVENT\r\n'
        'UID:${event.id}@eventhub.app\r\n'
        'DTSTAMP:$dtStamp\r\n'
        'DTSTART:$dtStart\r\n'
        'DTEND:$dtEnd\r\n'
        'SUMMARY:${_escape(event.title)}\r\n'
        'DESCRIPTION:${_escape(event.description)}\r\n'
        'CATEGORIES:${event.category}\r\n'
        'PRIORITY:${_priorityInt(event.priority)}\r\n'
        '${event.isRecurring && event.recurringType != "none" ? _rrule(event.recurringType) : ""}'
        'END:VEVENT\r\n'
        'END:VCALENDAR';
  }

  static String _formatDate(DateTime dt) {
    final u = dt.toUtc();
    return '${_p(u.year, 4)}${_p(u.month, 2)}${_p(u.day, 2)}'
        'T${_p(u.hour, 2)}${_p(u.minute, 2)}${_p(u.second, 2)}Z';
  }

  static String _p(int n, int width) => n.toString().padLeft(width, '0');

  static String _escape(String text) => text
      .replaceAll('\\', '\\\\')
      .replaceAll(';', '\\;')
      .replaceAll(',', '\\,')
      .replaceAll('\n', '\\n');

  static int _priorityInt(String priority) {
    switch (priority) {
      case 'High': return 1;
      case 'Low': return 9;
      default: return 5;
    }
  }

  static String _rrule(String type) {
    final freq = type.toUpperCase();
    return 'RRULE:FREQ=$freq\r\n';
  }
}