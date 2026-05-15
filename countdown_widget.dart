import 'dart:async';
import 'package:flutter/material.dart';

/// Self-contained countdown — each card has its own Timer.
/// Only the countdown text rebuilds every second, NOT the whole list.
/// This completely fixes the flickering/blinking issue.
class CountdownWidget extends StatefulWidget {
  final DateTime eventDate;
  final List<Color> gradient;

  const CountdownWidget({
    super.key,
    required this.eventDate,
    required this.gradient,
  });

  @override
  State<CountdownWidget> createState() => _CountdownWidgetState();
}

class _CountdownWidgetState extends State<CountdownWidget> {
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.eventDate.difference(DateTime.now());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() {
          _remaining = widget.eventDate.difference(DateTime.now());
        });
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_remaining.isNegative) return _passedBadge();

    final d = _remaining.inDays.toString().padLeft(2, '0');
    final h = (_remaining.inHours % 24).toString().padLeft(2, '0');
    final m = (_remaining.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_remaining.inSeconds % 60).toString().padLeft(2, '0');
    final c = widget.gradient[0];

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: widget.gradient[0].withOpacity(0.2)),
      ),
      child: Row(
        children: [
          // Colored boxes with white numbers
          _miniBox(d, 'D', c),
          _sep(c),
          _miniBox(h, 'H', c),
          _sep(c),
          _miniBox(m, 'M', c),
          _sep(c),
          _miniBox(s, 'S', c),
          const Spacer(),
          Icon(Icons.timer_outlined, size: 13, color: c.withOpacity(0.5)),
          const SizedBox(width: 3),
          Text('left',
              style: TextStyle(fontSize: 11, color: c.withOpacity(0.5))),
        ],
      ),
    );
  }

  Widget _miniBox(String value, String label, Color color) {
    return Container(
      width: 42,
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white, // Full white box
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.black, // Black number
              height: 1,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              fontSize: 8,
              color: Colors.grey[600],
              letterSpacing: 0.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _sep(Color color) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 3),
    child: Text(':',
        style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.bold,
            color: color.withOpacity(0.5))),
  );

  Widget _passedBadge() => Container(
    padding:
    const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    decoration: BoxDecoration(
      color: Colors.grey[100],
      borderRadius: BorderRadius.circular(10),
    ),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.check_circle_outline,
            size: 15, color: Colors.grey[500]),
        const SizedBox(width: 6),
        Text('Event has passed',
            style: TextStyle(
                color: Colors.grey[500],
                fontWeight: FontWeight.w600,
                fontSize: 13)),
      ],
    ),
  );
}

// ── Header countdown — white numbers on semi-transparent boxes ────────────
class HeaderCountdown extends StatefulWidget {
  final DateTime eventDate;
  const HeaderCountdown({super.key, required this.eventDate});

  @override
  State<HeaderCountdown> createState() => _HeaderCountdownState();
}

class _HeaderCountdownState extends State<HeaderCountdown> {
  late Timer _timer;
  late Duration _remaining;

  @override
  void initState() {
    super.initState();
    _remaining = widget.eventDate.difference(DateTime.now());
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) {
        setState(() =>
        _remaining = widget.eventDate.difference(DateTime.now()));
      }
    });
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_remaining.isNegative) {
      return Container(
        padding:
        const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: Colors.white24,
          borderRadius: BorderRadius.circular(10),
        ),
        child: const Text('Starting now! 🎉',
            style: TextStyle(color: Colors.white, fontSize: 14)),
      );
    }

    final d = _remaining.inDays.toString().padLeft(2, '0');
    final h = (_remaining.inHours % 24).toString().padLeft(2, '0');
    final m = (_remaining.inMinutes % 60).toString().padLeft(2, '0');
    final s = (_remaining.inSeconds % 60).toString().padLeft(2, '0');

    return Row(
      children: [
        _box(d, 'DAYS'),
        _sep(),
        _box(h, 'HRS'),
        _sep(),
        _box(m, 'MIN'),
        _sep(),
        _box(s, 'SEC'),
      ],
    );
  }

  Widget _box(String v, String label) => Container(
    width: 62,
    padding: const EdgeInsets.symmetric(vertical: 8),
    decoration: BoxDecoration(
      color: Colors.white.withOpacity(0.22),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: Colors.white38),
    ),
    child: Column(
      children: [
        Text(v,
            style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                height: 1)),
        const SizedBox(height: 2),
        Text(label,
            style: const TextStyle(
                fontSize: 9,
                color: Colors.white70,
                letterSpacing: 1.2)),
      ],
    ),
  );

  Widget _sep() => const Padding(
    padding: EdgeInsets.symmetric(horizontal: 3),
    child: Text(':',
        style: TextStyle(
            fontSize: 22,
            fontWeight: FontWeight.bold,
            color: Colors.white54)),
  );
}