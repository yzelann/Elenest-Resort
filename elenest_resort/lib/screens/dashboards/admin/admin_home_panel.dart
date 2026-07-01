import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/utils/responsive.dart';
import '../../../utils/constants.dart';
import 'admin_shared.dart';

class AdminHomePanel extends StatelessWidget {
  const AdminHomePanel({
    required this.loading,
    required this.pending,
    required this.confirmed,
    required this.cancelled,
    required this.totalReviews,
    required this.month,
    required this.bookedDates,
    required this.blockedDates,
    required this.onRefresh,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  final bool loading;
  final int pending;
  final int confirmed;
  final int cancelled;
  final int totalReviews;
  final DateTime month;
  final Set<DateTime> bookedDates;
  final Set<DateTime> blockedDates;
  final VoidCallback onRefresh;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  @override
  Widget build(BuildContext context) {
    final columns = context.responsive(mobile: 1, tablet: 2, desktop: 2);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPanel(
          child: Column(
            children: [
              Text(
                'Booking Dashboard',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  AdminPinkButton(
                    label: 'Refresh',
                    onPressed: loading ? null : onRefresh,
                  ),
                  const Spacer(),
                  Text(
                    'Pending: $pending • Confirmed: $confirmed • Cancelled: $cancelled • Total Reviews: $totalReviews',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  final gap = 16.0;
                  final cardWidth = columns == 1
                      ? constraints.maxWidth
                      : (constraints.maxWidth - gap) / 2;

                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      _StatCard(label: 'Total pending', value: '$pending', width: cardWidth),
                      _StatCard(label: 'Total confirmed', value: '$confirmed', width: cardWidth),
                      _StatCard(label: 'Total cancelled', value: '$cancelled', width: cardWidth),
                      _StatCard(label: 'Total Reviews', value: '$totalReviews', width: cardWidth),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        _BookedDatesCalendar(
          month: month,
          bookedDates: bookedDates,
          blockedDates: blockedDates,
          onPreviousMonth: onPreviousMonth,
          onNextMonth: onNextMonth,
        ),
      ],
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.label,
    required this.value,
    required this.width,
  });

  final String label;
  final String value;
  final double width;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AdminLayout.statPinkBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.pink.withValues(alpha: 0.35)),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  value,
                  style: GoogleFonts.poppins(
                    fontSize: 52,
                    height: 1,
                    fontWeight: FontWeight.w700,
                    color: AppColors.pink,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.poppins(
                  fontSize: 14,
                  height: 1.2,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

enum _DayStatus { past, available, booked, unavailable }

class _BookedDatesCalendar extends StatelessWidget {
  const _BookedDatesCalendar({
    required this.month,
    required this.bookedDates,
    required this.blockedDates,
    required this.onPreviousMonth,
    required this.onNextMonth,
  });

  final DateTime month;
  final Set<DateTime> bookedDates;
  final Set<DateTime> blockedDates;
  final VoidCallback onPreviousMonth;
  final VoidCallback onNextMonth;

  static const _weekdays = ['SUN', 'MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT'];

  DateTime _dateOnly(DateTime date) => DateTime(date.year, date.month, date.day);

  _DayStatus _statusFor(DateTime day) {
    final normalized = _dateOnly(day);
    final today = _dateOnly(DateTime.now());
    if (normalized.isBefore(today)) return _DayStatus.past;
    if (blockedDates.contains(normalized)) return _DayStatus.unavailable;
    if (bookedDates.contains(normalized)) return _DayStatus.booked;
    return _DayStatus.available;
  }

  @override
  Widget build(BuildContext context) {
    final monthLabel = DateFormat('MMMM yyyy').format(month);
    final firstDay = DateTime(month.year, month.month, 1);
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final leadingBlanks = firstDay.weekday % 7;

    return AdminPanel(
      borderColor: AppColors.pink.withValues(alpha: 0.45),
      padding: const EdgeInsets.fromLTRB(28, 24, 28, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Booked dates calendar',
            style: GoogleFonts.poppins(
              fontSize: 22,
              fontWeight: FontWeight.w700,
              color: AppColors.pink,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Dates marked Booked come from existing pending/confirmed bookings stored on this device.',
            style: GoogleFonts.poppins(
              fontSize: 13,
              color: Colors.grey.shade700,
            ),
          ),
          const SizedBox(height: 20),
          Row(
            children: [
              _CalendarArrowButton(icon: Icons.chevron_left, onPressed: onPreviousMonth),
              Expanded(
                child: Text(
                  monthLabel,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.poppins(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.dark,
                  ),
                ),
              ),
              _CalendarArrowButton(icon: Icons.chevron_right, onPressed: onNextMonth),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: AppColors.pink.withValues(alpha: 0.25)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: AppColors.pink.withValues(alpha: 0.08),
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(7)),
                  ),
                  child: Row(
                    children: _weekdays
                        .map(
                          (day) => Expanded(
                            child: Text(
                              day,
                              textAlign: TextAlign.center,
                              style: GoogleFonts.poppins(
                                fontSize: 12,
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
                  gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: 7,
                    childAspectRatio: 1.15,
                  ),
                  itemCount: leadingBlanks + daysInMonth,
                  itemBuilder: (context, index) {
                    if (index < leadingBlanks) {
                      return const SizedBox.shrink();
                    }
                    final day = index - leadingBlanks + 1;
                    final date = DateTime(month.year, month.month, day);
                    return _CalendarDayCell(
                      day: day,
                      status: _statusFor(date),
                    );
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          _CalendarLegendItem(
            label: 'Available',
            color: const Color(0xFF2E7D32),
            description: 'open for new bookings.',
          ),
          const SizedBox(height: 6),
          _CalendarLegendItem(
            label: 'Booked',
            color: AppColors.pink,
            description: 'another guest has a pending or confirmed stay including that night.',
          ),
          const SizedBox(height: 6),
          _CalendarLegendItem(
            label: 'Unavailable',
            color: AppColors.pink,
            description: 'blocked by resort calendar or rules.',
          ),
        ],
      ),
    );
  }
}

class _CalendarArrowButton extends StatelessWidget {
  const _CalendarArrowButton({required this.icon, required this.onPressed});

  final IconData icon;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton(
      onPressed: onPressed,
      style: OutlinedButton.styleFrom(
        minimumSize: const Size(36, 36),
        padding: EdgeInsets.zero,
        side: BorderSide(color: AppColors.pink.withValues(alpha: 0.35)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
      ),
      child: Icon(icon, size: 18, color: AppColors.pink),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({required this.day, required this.status});

  final int day;
  final _DayStatus status;

  @override
  Widget build(BuildContext context) {
    late Color background;
    late Color border;
    late Color textColor;

    switch (status) {
      case _DayStatus.past:
        background = Colors.white;
        border = Colors.grey.shade300;
        textColor = Colors.grey.shade500;
      case _DayStatus.available:
        background = const Color(0xFFE8F5E9);
        border = const Color(0xFF81C784);
        textColor = AppColors.dark;
      case _DayStatus.booked:
        background = AppColors.pink.withValues(alpha: 0.12);
        border = AppColors.pink.withValues(alpha: 0.55);
        textColor = AppColors.pink;
      case _DayStatus.unavailable:
        background = Colors.white;
        border = AppColors.pink.withValues(alpha: 0.35);
        textColor = AppColors.pink;
    }

    return Container(
      margin: const EdgeInsets.all(1),
      decoration: BoxDecoration(
        color: background,
        border: Border.all(color: border),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(
            '$day',
            style: GoogleFonts.poppins(
              fontSize: 14,
              fontWeight: FontWeight.w600,
              color: textColor,
            ),
          ),
          if (status == _DayStatus.past)
            Text(
              'PAST',
              style: GoogleFonts.poppins(
                fontSize: 8,
                color: Colors.grey.shade400,
                letterSpacing: 0.4,
              ),
            ),
        ],
      ),
    );
  }
}

class _CalendarLegendItem extends StatelessWidget {
  const _CalendarLegendItem({
    required this.label,
    required this.color,
    required this.description,
  });

  final String label;
  final Color color;
  final String description;

  @override
  Widget build(BuildContext context) {
    return RichText(
      text: TextSpan(
        style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade700),
        children: [
          TextSpan(
            text: label,
            style: TextStyle(color: color, fontWeight: FontWeight.w700),
          ),
          TextSpan(text: ' — $description'),
        ],
      ),
    );
  }
}
