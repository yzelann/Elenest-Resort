import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../services/api_service.dart';
import '../services/realtime_sync_service.dart';
import '../utils/constants.dart';

/// Date picker that reloads blocked/booked dates while open.
class RealtimeAvailabilityDatePicker {
  RealtimeAvailabilityDatePicker._();

  static DateTime dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  /// Shows a calendar dialog that stays in sync with reservations and blocks.
  static Future<DateTime?> show({
    required BuildContext context,
    required DateTime initialDate,
    required DateTime firstDate,
    required DateTime lastDate,
    Set<DateTime>? unavailableDates,
    String? roomId,
    String title = 'Select date',
  }) {
    return showDialog<DateTime>(
      context: context,
      builder: (ctx) => _RealtimeAvailabilityDatePickerDialog(
        initialDate: initialDate,
        firstDate: dateOnly(firstDate),
        lastDate: dateOnly(lastDate),
        initialUnavailableDates: unavailableDates ?? const {},
        roomId: roomId,
        title: title,
      ),
    );
  }
}

class _RealtimeAvailabilityDatePickerDialog extends StatefulWidget {
  const _RealtimeAvailabilityDatePickerDialog({
    required this.initialDate,
    required this.firstDate,
    required this.lastDate,
    required this.initialUnavailableDates,
    required this.roomId,
    required this.title,
  });

  final DateTime initialDate;
  final DateTime firstDate;
  final DateTime lastDate;
  final Set<DateTime> initialUnavailableDates;
  final String? roomId;
  final String title;

  @override
  State<_RealtimeAvailabilityDatePickerDialog> createState() =>
      _RealtimeAvailabilityDatePickerDialogState();
}

class _RealtimeAvailabilityDatePickerDialogState
    extends State<_RealtimeAvailabilityDatePickerDialog> {
  static const _weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  late Set<DateTime> _unavailableDates;
  late DateTime _focusedMonth;
  StreamSubscription<void>? _availabilitySub;
  bool _refreshing = false;

  DateTime get _today => RealtimeAvailabilityDatePicker.dateOnly(DateTime.now());

  @override
  void initState() {
    super.initState();
    _unavailableDates = Set<DateTime>.from(widget.initialUnavailableDates);
    _focusedMonth = DateTime(
      widget.initialDate.year,
      widget.initialDate.month,
    );
    _refreshAvailability();
    _availabilitySub =
        RealtimeSyncService.instance.subscribeAvailability(_refreshAvailability);
  }

  @override
  void dispose() {
    _availabilitySub?.cancel();
    super.dispose();
  }

  Future<void> _refreshAvailability() async {
    if (_refreshing) return;
    _refreshing = true;
    try {
      final unavailable = await ApiService.instance.getUnavailableDates(
        roomId: widget.roomId,
      );
      if (!mounted) return;
      setState(() => _unavailableDates = unavailable);
    } catch (_) {
      // Keep showing the calendar with the last known availability.
    } finally {
      _refreshing = false;
    }
  }

  bool _isDaySelectable(DateTime day) {
    final normalized = RealtimeAvailabilityDatePicker.dateOnly(day);
    if (normalized.isBefore(_today)) return false;
    if (normalized.isBefore(widget.firstDate)) return false;
    if (normalized.isAfter(widget.lastDate)) return false;
    return !_unavailableDates.contains(normalized);
  }

  bool _hasSelectableDayInMonth(DateTime month) {
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    for (var day = 1; day <= daysInMonth; day++) {
      if (_isDaySelectable(DateTime(month.year, month.month, day))) {
        return true;
      }
    }
    return false;
  }

  void _shiftMonth(int delta) {
    setState(() {
      _focusedMonth = DateTime(
        _focusedMonth.year,
        _focusedMonth.month + delta,
      );
    });
  }

  bool get _canGoPrevious {
    final prev = DateTime(_focusedMonth.year, _focusedMonth.month - 1);
    final lastDayPrev = DateTime(prev.year, prev.month + 1, 0);
    return !lastDayPrev.isBefore(widget.firstDate);
  }

  bool get _canGoNext {
    final next = DateTime(_focusedMonth.year, _focusedMonth.month + 1);
    return !DateTime(next.year, next.month, 1).isAfter(widget.lastDate);
  }

  @override
  Widget build(BuildContext context) {
    final monthLabel = DateFormat('MMMM yyyy').format(_focusedMonth);
    final firstDay = DateTime(_focusedMonth.year, _focusedMonth.month, 1);
    final daysInMonth =
        DateTime(_focusedMonth.year, _focusedMonth.month + 1, 0).day;
    final leadingBlanks = firstDay.weekday % 7;
    final hasAnySelectable = _hasSelectableDayInMonth(_focusedMonth);

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titlePadding: const EdgeInsets.fromLTRB(24, 20, 24, 0),
      contentPadding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
      title: Text(
        widget.title,
        textAlign: TextAlign.center,
        style: GoogleFonts.greatVibes(
          fontSize: 32,
          color: AppColors.pink,
          height: 1.1,
        ),
      ),
      content: SizedBox(
        width: 320,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _MonthArrow(
                  icon: Icons.chevron_left,
                  enabled: _canGoPrevious,
                  onPressed: () => _shiftMonth(-1),
                ),
                Expanded(
                  child: Text(
                    monthLabel,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.greatVibes(
                      fontSize: 26,
                      color: AppColors.dark,
                      height: 1.1,
                    ),
                  ),
                ),
                _MonthArrow(
                  icon: Icons.chevron_right,
                  enabled: _canGoNext,
                  onPressed: () => _shiftMonth(1),
                ),
              ],
            ),
            if (_refreshing)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: LinearProgressIndicator(
                  minHeight: 2,
                  color: AppColors.pink.withValues(alpha: 0.7),
                  backgroundColor: AppColors.pink.withValues(alpha: 0.12),
                ),
              ),
            const SizedBox(height: 12),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.pink.withValues(alpha: 0.25)),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Column(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.pink.withValues(alpha: 0.08),
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(9),
                      ),
                    ),
                    child: Row(
                      children: _weekdays
                          .map(
                            (day) => Expanded(
                              child: Text(
                                day,
                                textAlign: TextAlign.center,
                                style: GoogleFonts.poppins(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.pink,
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  GridView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    gridDelegate:
                        const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 7,
                      childAspectRatio: 1.1,
                    ),
                    itemCount: leadingBlanks + daysInMonth,
                    itemBuilder: (context, index) {
                      if (index < leadingBlanks) {
                        return const SizedBox.shrink();
                      }
                      final day = index - leadingBlanks + 1;
                      final date = RealtimeAvailabilityDatePicker.dateOnly(
                        DateTime(_focusedMonth.year, _focusedMonth.month, day),
                      );
                      final selectable = _isDaySelectable(date);
                      final isPast = date.isBefore(_today);
                      final isUnavailable =
                          !isPast && _unavailableDates.contains(date);

                      return _CalendarDayCell(
                        day: day,
                        selectable: selectable,
                        isPast: isPast,
                        isUnavailable: isUnavailable,
                        onTap: selectable
                            ? () => Navigator.of(context).pop(date)
                            : null,
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (!hasAnySelectable)
              Text(
                'No available dates this month.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              )
            else
              Text(
                'Tap an open date to select it.',
                textAlign: TextAlign.center,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(
            'Cancel',
            style: GoogleFonts.poppins(
              color: AppColors.pink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

class _MonthArrow extends StatelessWidget {
  const _MonthArrow({
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: enabled ? onPressed : null,
      icon: Icon(icon, color: enabled ? AppColors.pink : Colors.grey.shade400),
      visualDensity: VisualDensity.compact,
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.day,
    required this.selectable,
    required this.isPast,
    required this.isUnavailable,
    required this.onTap,
  });

  final int day;
  final bool selectable;
  final bool isPast;
  final bool isUnavailable;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    late Color background;
    late Color border;
    late Color textColor;

    if (isPast) {
      background = Colors.white;
      border = Colors.grey.shade300;
      textColor = Colors.grey.shade400;
    } else if (isUnavailable) {
      background = AppColors.pink.withValues(alpha: 0.1);
      border = AppColors.pink.withValues(alpha: 0.35);
      textColor = AppColors.pink.withValues(alpha: 0.55);
    } else {
      background = const Color(0xFFE8F5E9);
      border = const Color(0xFF81C784);
      textColor = AppColors.dark;
    }

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          margin: const EdgeInsets.all(1),
          decoration: BoxDecoration(
            color: background,
            border: Border.all(
              color: border,
              width: selectable ? 1.5 : 1,
            ),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '$day',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textColor,
                  decoration: isUnavailable ? TextDecoration.lineThrough : null,
                ),
              ),
              if (isPast)
                Text(
                  'past',
                  style: GoogleFonts.poppins(
                    fontSize: 7,
                    color: Colors.grey.shade400,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
