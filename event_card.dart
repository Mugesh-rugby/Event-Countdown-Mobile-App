import 'package:flutter/material.dart';
import 'package:event_countdown/models/event_model.dart';

class EventCard extends StatelessWidget {
  final EventModel event;
  final bool isNext;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onShare;
  final VoidCallback? onExportICS;
  final VoidCallback? onTap;
  final VoidCallback? onSync;

  const EventCard({
    super.key,
    required this.event,
    this.isNext = false,
    this.onEdit,
    this.onDelete,
    this.onShare,
    this.onExportICS,
    this.onTap,
    this.onSync,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: isNext ? 6 : 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: isNext
            ? const BorderSide(color: Color(0xFF0F766E), width: 2)
            : BorderSide.none,
      ),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      child: ListTile(
        onTap: onTap,
        contentPadding:
        const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        title: Text(
          event.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(event.category),
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') onEdit?.call();
            if (value == 'delete') onDelete?.call();
            if (value == 'share') onShare?.call();
            if (value == 'export') onExportICS?.call();
            if (value == 'sync') onSync?.call();   // ✅ ADD THIS
          },
          itemBuilder: (context) => [
            const PopupMenuItem(value: 'edit', child: Text('Edit')),
            const PopupMenuItem(value: 'delete', child: Text('Delete')),
            const PopupMenuItem(value: 'share', child: Text('Share')),
            const PopupMenuItem(value: 'export', child: Text('Export ICS')),
            if (onSync != null)
              const PopupMenuItem(value: 'sync', child: Text('Sync to Calendar')),
          ],
        ),
      ),
    );
  }
}