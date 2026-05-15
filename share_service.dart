import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:event_countdown/models/event_model.dart';

class ShareService {

  static Future<void> shareEventText(EventModel event) async {
    final dt = event.dateTime;

    final text = '''
🎉 ${event.title}

📅 ${dt.toLocal()}
🏷️ Category: ${event.category}
⚡ Priority: ${event.priority}

${event.description != 'No description' ? event.description : ''}

Shared from EventHub
''';

    await Share.share(
      text.trim(),
      subject: event.title,
    );
  }

  static Future<void> shareAsICS(
      EventModel event, BuildContext context) async {
    // Simple fallback share
    await shareEventText(event);
  }
}