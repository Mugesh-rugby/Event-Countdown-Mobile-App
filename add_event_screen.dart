import 'package:flutter/material.dart';
import 'package:event_countdown/models/event_model.dart';
import 'package:event_countdown/services/event_service.dart';
import 'package:event_countdown/core/constants/app_colors.dart';
import 'package:event_countdown/services/notification_service.dart';
import 'package:event_countdown/screens/home/location_picker_screen.dart';

class AddEventScreen extends StatefulWidget {
  final EventModel? event;
  const AddEventScreen({super.key, this.event});

  @override
  State<AddEventScreen> createState() => _AddEventScreenState();
}

class _AddEventScreenState extends State<AddEventScreen> {
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _customCategoryCtrl = TextEditingController();
  final FocusNode _titleFocus = FocusNode();
  final FocusNode _descFocus = FocusNode();
  final EventService _eventService = EventService();

  DateTime? _selectedDateTime;

  double? _latitude;
  double? _longitude;
  String _category = 'General';
  bool _isCustomCategory = false;
  String _priority = 'Medium';
  bool _isPrivate = false;
  bool _isRecurring = false;
  String _recurringType = 'weekly';
  bool _notificationsEnabled = true;
  bool _isLoading = false;
  List<int> _selectedReminders = [1440, 60]; // default 1 day + 1 hour
  double? _selectedLat;
  double? _selectedLng;


  bool get _isEdit => widget.event != null;

  static const List<String> _presetCategories = [
    'General', 'Birthday', 'Exam', 'Meeting', 'Anniversary', 'Other',
  ];

  static const Map<String, IconData> _catIcons = {
    'General':     Icons.event_outlined,
    'Birthday':    Icons.cake_outlined,
    'Exam':        Icons.school_outlined,
    'Meeting':     Icons.groups_outlined,
    'Anniversary': Icons.favorite_outline,
    'Other':       Icons.star_outline,
  };

  static const Map<String, Color> _catColors = {
    'General':     Color(0xFF0F766E),
    'Birthday':    Color(0xFFEC4899),
    'Exam':        Color(0xFF0EA5E9),
    'Meeting':     Color(0xFF10B981),
    'Anniversary': Color(0xFFF59E0B),
    'Other':       Color(0xFF64748B),
  };

  static const Map<String, Color> _priorityColors = {
    'High':   Color(0xFFEF4444),
    'Medium': Color(0xFFF59E0B),
    'Low':    Color(0xFF22C55E),
  };

  static const Map<String, IconData> _priorityIcons = {
    'High':   Icons.keyboard_double_arrow_up_rounded,
    'Medium': Icons.remove_rounded,
    'Low':    Icons.keyboard_double_arrow_down_rounded,
  };

  static const List<String> _recurringOptions = [
    'daily', 'weekly', 'monthly', 'yearly',
  ];

  @override
  void initState() {
    super.initState();
    if (_isEdit) {
      final e = widget.event!;
      _titleCtrl.text = e.title;
      _descCtrl.text =
      e.description == 'No description' ? '' : e.description;
      _selectedDateTime = e.dateTime;
      _priority = e.priority;
      _isPrivate = e.isPrivate;
      _isRecurring = e.isRecurring;
      _recurringType =
      e.recurringType == 'none' ? 'weekly' : e.recurringType;
      _notificationsEnabled = e.notificationsEnabled;
      _selectedReminders = List<int>.from(e.reminderMinutes);
      // ✅ ADD THESE TWO LINES
      _selectedLat = e.latitude;
      _selectedLng = e.longitude;


      if (_presetCategories.contains(e.category)) {
        _category = e.category;
        _isCustomCategory = false;
      } else {
        _isCustomCategory = true;
        _customCategoryCtrl.text = e.category;
      }
    }
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _customCategoryCtrl.dispose();
    _titleFocus.dispose();
    _descFocus.dispose();
    super.dispose();
  }

  Color get _accent => _isCustomCategory
      ? const Color(0xFF0F766E)
      : (_catColors[_category] ?? const Color(0xFF0F766E));

  String get _effectiveCategory => _isCustomCategory
      ? (_customCategoryCtrl.text.trim().isEmpty
      ? 'General'
      : _customCategoryCtrl.text.trim())
      : _category;

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime ??
          DateTime.now().add(const Duration(days: 1)),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime(2100),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
            colorScheme: ColorScheme.light(primary: _accent)),
        child: child!,
      ),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: _selectedDateTime != null
          ? TimeOfDay.fromDateTime(_selectedDateTime!)
          : TimeOfDay.now(),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
            colorScheme: ColorScheme.light(primary: _accent)),
        child: child!,
      ),
    );
    if (time == null) return;

    setState(() {
      _selectedDateTime = DateTime(
          date.year, date.month, date.day, time.hour, time.minute);
    });
  }

  String _formatDT(DateTime dt) {
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    final h =
    dt.hour == 0 ? 12 : (dt.hour > 12 ? dt.hour - 12 : dt.hour);
    final m = dt.minute.toString().padLeft(2, '0');
    final p = dt.hour >= 12 ? 'PM' : 'AM';
    return '${months[dt.month - 1]} ${dt.day}, ${dt.year}  $h:$m $p';
  }

  void _save() async {
    FocusScope.of(context).unfocus();

    if (_titleCtrl.text.trim().isEmpty) {
      _snack('Event title is required', isError: true);
      _titleFocus.requestFocus();
      return;
    }
    if (_selectedDateTime == null) {
      _snack('Please select a date and time', isError: true);
      return;
    }

    setState(() => _isLoading = true);

    final event = EventModel(
      id: _isEdit
          ? widget.event!.id
          : DateTime.now().millisecondsSinceEpoch.toString(),
      title: _titleCtrl.text.trim(),
      description: _descCtrl.text.trim().isEmpty
          ? 'No description'
          : _descCtrl.text.trim(),
      dateTime: _selectedDateTime!,
      category: _effectiveCategory,
      priority: _priority,
      isPrivate: _isPrivate,
      isRecurring: _isRecurring,
      recurringType: _isRecurring ? _recurringType : 'none',
      notificationsEnabled: _notificationsEnabled,
      reminderMinutes: _selectedReminders,
      latitude: _selectedLat,
      longitude: _selectedLng,
    );

    try {
      if (_isEdit) {
        await _eventService.updateEvent(event);
      } else {
        await _eventService.addEvent(event);
      }

      await NotificationService().scheduleEventNotifications(event);
      if (mounted) {
        _snack(_isEdit ? 'Event updated!' : 'Event saved!');
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) _snack('Error: $e', isError: true);
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      backgroundColor: isError ? Colors.red[400] : Colors.green[600],
      behavior: SnackBarBehavior.floating,
      shape:
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        title: Text(_isEdit ? 'Edit Event' : 'New Event',
            style: const TextStyle(fontWeight: FontWeight.bold)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [

            // ── Event Title * MANDATORY ─────────────────────────────
            _mandatoryLabel('Event Title'),
            const SizedBox(height: 8),
            TextField(
              controller: _titleCtrl,
              focusNode: _titleFocus,
              textInputAction: TextInputAction.next,
              onSubmitted: (_) =>
                  FocusScope.of(context).requestFocus(_descFocus),
              style: const TextStyle(fontSize: 16),
              decoration: _deco(
                hint: 'e.g. Birthday Party, Final Exam',
                icon: Icons.title_rounded,
              ),
            ),

            const SizedBox(height: 20),

            // ── Description OPTIONAL ──────────────────────────────────
            _optionalLabel('Description'),
            const SizedBox(height: 8),
            TextField(
              controller: _descCtrl,
              focusNode: _descFocus,
              maxLines: 3,
              textInputAction: TextInputAction.done,
              onSubmitted: (_) => FocusScope.of(context).unfocus(),
              decoration: _deco(
                hint: 'Add a note about this event...',
                icon: Icons.notes_rounded,
                multiline: true,
              ),
            ),

            const SizedBox(height: 20),

            // ── Date & Time * MANDATORY ──────────────────────────────
            _mandatoryLabel('Date & Time'),
            const SizedBox(height: 8),
            GestureDetector(
              onTap: _pickDateTime,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _selectedDateTime != null
                        ? _accent
                        : Colors.grey[300]!,
                    width: _selectedDateTime != null ? 2 : 1,
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: _accent.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.calendar_month_outlined,
                          color: _accent, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        _selectedDateTime != null
                            ? _formatDT(_selectedDateTime!)
                            : 'Tap to select date & time',
                        style: TextStyle(
                          color: _selectedDateTime != null
                              ? const Color(0xFF1F2937)
                              : Colors.grey[400],
                          fontSize: 15,
                          fontWeight: _selectedDateTime != null
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                    Icon(Icons.chevron_right, color: Colors.grey[400]),
                  ],
                ),
              ),
            ),

// ── Location OPTIONAL ─────────────────────────────────────
            _optionalLabel('Location'),
            const SizedBox(height: 8),

            ElevatedButton.icon(
              onPressed: () async {
                final result = await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const LocationPickerScreen(),
                  ),
                );

                if (result != null) {
                  setState(() {
                    _selectedLat = result['lat'];
                    _selectedLng = result['lng'];
                  });
                }
              },
              icon: const Icon(Icons.location_on),
              label: Text(
                _selectedLat == null
                    ? "Pick Location"
                    : "Location Selected ✅",
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: _accent,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
                minimumSize: const Size(double.infinity, 50),
              ),
            ),

            const SizedBox(height: 22),

            // ── Category OPTIONAL ─────────────────────────────────────
            _optionalLabel('Category'),
            const SizedBox(height: 10),

            // Scrollable preset pills + Custom pill
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  ..._presetCategories.map((cat) {
                    final sel = !_isCustomCategory && _category == cat;
                    final color = _catColors[cat]!;
                    return GestureDetector(
                      onTap: () => setState(() {
                        _category = cat;
                        _isCustomCategory = false;
                      }),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        margin: const EdgeInsets.only(right: 8),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 9),
                        decoration: BoxDecoration(
                          color: sel ? color : Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: sel ? color : Colors.grey[300]!,
                            width: sel ? 2 : 1,
                          ),
                          boxShadow: sel
                              ? [
                            BoxShadow(
                                color: color.withOpacity(0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2))
                          ]
                              : [],
                        ),
                        child: Row(
                          children: [
                            Icon(_catIcons[cat],
                                size: 14,
                                color: sel ? Colors.white : color),
                            const SizedBox(width: 5),
                            Text(cat,
                                style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    fontSize: 12,
                                    color: sel
                                        ? Colors.white
                                        : Colors.grey[700])),
                          ],
                        ),
                      ),
                    );
                  }).toList(),

                  // ── Custom category pill ──
                  GestureDetector(
                    onTap: () => setState(() {
                      _isCustomCategory = true;
                      _category = '';
                    }),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 9),
                      decoration: BoxDecoration(
                        color: _isCustomCategory
                            ? const Color(0xFF0F766E)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: _isCustomCategory
                              ? const Color(0xFF0F766E)
                              : Colors.grey[300]!,
                          width: _isCustomCategory ? 2 : 1,
                        ),
                        boxShadow: _isCustomCategory
                            ? [
                          BoxShadow(
                              color: const Color(0xFF0F766E)
                                  .withOpacity(0.3),
                              blurRadius: 6,
                              offset: const Offset(0, 2))
                        ]
                            : [],
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.add_rounded,
                              size: 14,
                              color: _isCustomCategory
                                  ? Colors.white
                                  : Colors.grey[600]),
                          const SizedBox(width: 5),
                          Text('Custom',
                              style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 12,
                                  color: _isCustomCategory
                                      ? Colors.white
                                      : Colors.grey[700])),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),

            // Custom category text input
            if (_isCustomCategory) ...[
              const SizedBox(height: 10),
              TextField(
                controller: _customCategoryCtrl,
                textInputAction: TextInputAction.done,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Type your category name...',
                  hintStyle: TextStyle(color: Colors.grey[400]),
                  filled: true,
                  fillColor: Colors.white,
                  prefixIcon: const Icon(Icons.label_outline,
                      color: Color(0xFF0F766E)),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                    const BorderSide(color: Color(0xFF0F766E)),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide(color: Colors.grey[300]!),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                        color: Color(0xFF0F766E), width: 2),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 22),

            // ── Priority OPTIONAL — menu list style ───────────────────
            _optionalLabel('Priority'),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Column(
                children: ['High', 'Medium', 'Low'].map((p) {
                  final sel = _priority == p;
                  final color = _priorityColors[p]!;
                  final isLast = p == 'Low';
                  return Column(
                    children: [
                      InkWell(
                        onTap: () => setState(() => _priority = p),
                        borderRadius: isLast
                            ? const BorderRadius.vertical(
                            bottom: Radius.circular(14))
                            : BorderRadius.zero,
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 14),
                          child: Row(
                            children: [
                              Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: color,
                                  shape: BoxShape.circle,
                                ),
                              ),
                              const SizedBox(width: 10),
                              Icon(_priorityIcons[p],
                                  size: 18, color: color),
                              const SizedBox(width: 10),
                              Text(p,
                                  style: TextStyle(
                                    fontSize: 15,
                                    fontWeight: sel
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: sel
                                        ? color
                                        : Colors.grey[800],
                                  )),
                              const Spacer(),
                              if (sel)
                                Icon(Icons.check_rounded,
                                    color: color, size: 20),
                            ],
                          ),
                        ),
                      ),
                      if (!isLast)
                        Divider(
                          height: 1,
                          color: Colors.grey[100],
                          indent: 16,
                          endIndent: 16,
                        ),
                    ],
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 20),

            // ── Toggles ───────────────────────────────────────────────
            _toggleCard(
              icon: Icons.lock_outline,
              iconColor: const Color(0xFF0F766E),
              title: 'Private Event',
              subtitle: 'Only visible to you',
              value: _isPrivate,
              onChanged: (v) => setState(() => _isPrivate = v),
            ),
            const SizedBox(height: 10),
            _toggleCard(
              icon: Icons.notifications_outlined,
              iconColor: const Color(0xFF0EA5E9),
              title: 'Notifications',
              subtitle: 'Remind me 1 day and 1 hour before',
              value: _notificationsEnabled,
              onChanged: (v) =>
                  setState(() => _notificationsEnabled = v),
            ),
            if (_notificationsEnabled) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Reminder Time',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[700],
                      ),
                    ),
                    const SizedBox(height: 12),

                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: {
                        5: '5 min',
                        15: '15 min',
                        30: '30 min',
                        60: '1 hour',
                        1440: '1 day',
                      }.entries.map((entry) {
                        final minutes = entry.key;
                        final label = entry.value;
                        final selected =
                        _selectedReminders.contains(minutes);

                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              if (selected) {
                                _selectedReminders.remove(minutes);
                              } else {
                                _selectedReminders.add(minutes);
                              }
                            });
                          },
                          child: AnimatedContainer(
                            duration:
                            const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: selected
                                  ? _accent
                                  : Colors.grey[100],
                              borderRadius:
                              BorderRadius.circular(20),
                            ),
                            child: Text(
                              label,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w600,
                                color: selected
                                    ? Colors.white
                                    : Colors.grey[700],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            _toggleCard(
              icon: Icons.repeat_rounded,
              iconColor: const Color(0xFF10B981),
              title: 'Recurring Event',
              subtitle: 'Repeat this event',
              value: _isRecurring,
              onChanged: (v) => setState(() => _isRecurring = v),
            ),

            if (_isRecurring) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Repeat frequency',
                        style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[700])),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: _recurringOptions.map((r) {
                        final sel = _recurringType == r;
                        return GestureDetector(
                          onTap: () =>
                              setState(() => _recurringType = r),
                          child: AnimatedContainer(
                            duration:
                            const Duration(milliseconds: 150),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 8),
                            decoration: BoxDecoration(
                              color: sel
                                  ? const Color(0xFF10B981)
                                  : Colors.grey[100],
                              borderRadius:
                              BorderRadius.circular(20),
                            ),
                            child: Text(
                              r[0].toUpperCase() + r.substring(1),
                              style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: sel
                                      ? Colors.white
                                      : Colors.grey[700]),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 32),

            // ── Save Button ───────────────────────────────────────────
            SizedBox(
              width: double.infinity,
              height: 56,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _accent,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16)),
                ),
                child: _isLoading
                    ? const SizedBox(
                    height: 24,
                    width: 24,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2.5))
                    : Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(_isEdit
                        ? Icons.check_rounded
                        : Icons.add_rounded),
                    const SizedBox(width: 8),
                    Text(
                      _isEdit ? 'Update Event' : 'Save Event',
                      style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
          ],
        ),
      ),
    );
  }

  Widget _mandatoryLabel(String text) {
    return RichText(
      text: TextSpan(
        children: [
          TextSpan(
            text: text,
            style: const TextStyle(
              fontWeight: FontWeight.w600,
              fontSize: 14,
              color: Color(0xFF374151),
            ),
          ),
          const TextSpan(
            text: ' *',
            style: TextStyle(
              color: Colors.red,
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _optionalLabel(String text) {
    return Row(
      children: [
        Text(text,
            style: const TextStyle(
                fontWeight: FontWeight.w600,
                fontSize: 14,
                color: Color(0xFF374151))),
        const SizedBox(width: 6),
        Text('(optional)',
            style: TextStyle(fontSize: 12, color: Colors.grey[400])),
      ],
    );
  }

  InputDecoration _deco({
    required String hint,
    required IconData icon,
    bool multiline = false,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: TextStyle(color: Colors.grey[400]),
      filled: true,
      fillColor: Colors.white,
      prefixIcon: multiline
          ? Padding(
          padding: const EdgeInsets.only(bottom: 40),
          child: Icon(icon, color: _accent))
          : Icon(icon, color: _accent),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: Colors.grey[300]!),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(14),
        borderSide: BorderSide(color: _accent, width: 2),
      ),
    );
  }

  Widget _toggleCard({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      padding:
      const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: iconColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 14)),
                Text(subtitle,
                    style: TextStyle(
                        color: Colors.grey[500], fontSize: 12)),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: iconColor,
          ),
        ],
      ),
    );
  }
}