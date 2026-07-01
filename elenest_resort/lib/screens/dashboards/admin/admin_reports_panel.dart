import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/utils/responsive.dart';
import '../../../utils/constants.dart';
import 'admin_shared.dart';

class AdminReportsPanel extends StatelessWidget {
  const AdminReportsPanel({
    required this.loading,
    required this.pending,
    required this.confirmed,
    required this.cancelled,
    required this.monthlyIncome,
    required this.totalIncome,
    required this.monthlyCounts,
    required this.monthlyRevenue,
    required this.roomTypeCounts,
    required this.validBookings,
    required this.onRefresh,
  });

  final bool loading;
  final int pending;
  final int confirmed;
  final int cancelled;
  final double monthlyIncome;
  final double totalIncome;
  final List<int> monthlyCounts;
  final List<double> monthlyRevenue;
  final Map<String, int> roomTypeCounts;
  final int validBookings;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final twoColumns = context.screenWidth >= AppBreakpoints.tablet;
    final mostRoom = _mostPopularRoom(roomTypeCounts);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (loading)
          const Padding(
            padding: EdgeInsets.only(bottom: 20),
            child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        LayoutBuilder(
          builder: (context, constraints) {
            final gap = 20.0;
            final cardWidth = twoColumns
                ? (constraints.maxWidth - gap) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                _IncomeCard(
                  width: cardWidth,
                  value: formatPhp(monthlyIncome),
                  label: 'Monthly income (confirmed)',
                ),
                _IncomeCard(
                  width: cardWidth,
                  value: formatPhp(totalIncome),
                  label: 'Total income (confirmed)',
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        LayoutBuilder(
          builder: (context, constraints) {
            final gap = 20.0;
            final cardWidth = twoColumns
                ? (constraints.maxWidth - gap) / 2
                : constraints.maxWidth;

            return Wrap(
              spacing: gap,
              runSpacing: gap,
              children: [
                SizedBox(
                  width: cardWidth,
                  child: AdminPanel(
                    child: _ReservationsByStatusChart(
                      pending: pending,
                      confirmed: confirmed,
                      cancelled: cancelled,
                    ),
                  ),
                ),
                SizedBox(
                  width: cardWidth,
                  child: AdminPanel(
                    child: _SixMonthTrendChart(
                      counts: monthlyCounts,
                      revenue: monthlyRevenue,
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 20),
        AdminPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Bookings by status',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.pink,
                ),
              ),
              const SizedBox(height: 16),
              _StatusRow(label: 'Pending', count: pending),
              _StatusRow(label: 'Confirmed', count: confirmed),
              _StatusRow(label: 'Cancelled', count: cancelled),
            ],
          ),
        ),
        const SizedBox(height: 20),
        AdminPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Analytics',
                style: GoogleFonts.poppins(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.pink,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Stats derived from live bookings in Supabase.',
                style: GoogleFonts.poppins(
                  fontSize: 13,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 20),
              LayoutBuilder(
                builder: (context, constraints) {
                  final gap = 16.0;
                  final cardWidth = twoColumns
                      ? (constraints.maxWidth - gap) / 2
                      : constraints.maxWidth;

                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      _AnalyticsStatCard(
                        width: cardWidth,
                        value: '${mostRoom.value}',
                        label: '${mostRoom.key} (most)',
                      ),
                      _AnalyticsStatCard(
                        width: cardWidth,
                        value: '$validBookings',
                        label: 'Bookings with valid check-in/out',
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 20),
              Text(
                'Room type distribution',
                style: GoogleFonts.poppins(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AdminLayout.greenTitle,
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: roomTypeCounts.entries
                    .map(
                      (entry) => Container(
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: AdminLayout.greenTitle.withValues(alpha: 0.12),
                          borderRadius: BorderRadius.circular(999),
                          border: Border.all(
                            color: AdminLayout.greenTitle.withValues(alpha: 0.35),
                          ),
                        ),
                        child: Text(
                          '${entry.key} - ${entry.value}',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: AdminLayout.greenTitle,
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  MapEntry<String, int> _mostPopularRoom(Map<String, int> counts) {
    if (counts.isEmpty) return const MapEntry('Couple room', 0);
    return counts.entries.reduce((a, b) => a.value >= b.value ? a : b);
  }
}

class _IncomeCard extends StatelessWidget {
  const _IncomeCard({
    required this.width,
    required this.value,
    required this.label,
  });

  final double width;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: AdminPanel(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 22),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                value,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 42,
                  fontWeight: FontWeight.w700,
                  color: AppColors.pink,
                ),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ReservationsByStatusChart extends StatelessWidget {
  const _ReservationsByStatusChart({
    required this.pending,
    required this.confirmed,
    required this.cancelled,
  });

  final int pending;
  final int confirmed;
  final int cancelled;

  @override
  Widget build(BuildContext context) {
    final maxValue = [pending, confirmed, cancelled, 1].reduce((a, b) => a > b ? a : b);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Reservations by status',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AdminLayout.greenTitle,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'Volume of pending, confirmed, and cancelled reservations',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 28),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            _BarColumn(
              label: 'Pending',
              value: pending,
              maxValue: maxValue,
              color: const Color(0xFFBF8040),
            ),
            _BarColumn(
              label: 'Confirmed',
              value: confirmed,
              maxValue: maxValue,
              color: const Color(0xFF2E7D32),
            ),
            _BarColumn(
              label: 'Cancelled',
              value: cancelled,
              maxValue: maxValue,
              color: Colors.grey.shade400,
            ),
          ],
        ),
      ],
    );
  }
}

class _BarColumn extends StatelessWidget {
  const _BarColumn({
    required this.label,
    required this.value,
    required this.maxValue,
    required this.color,
  });

  final String label;
  final int value;
  final int maxValue;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const maxBarHeight = 120.0;
    final barHeight = value == 0 ? 0.0 : (value / maxValue) * maxBarHeight;

    return Column(
      children: [
        Container(
          width: 56,
          height: maxBarHeight,
          alignment: Alignment.bottomCenter,
          child: Container(
            width: 48,
            height: barHeight,
            decoration: BoxDecoration(
              color: value == 0 ? Colors.transparent : color,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: Colors.grey.shade700,
          ),
        ),
      ],
    );
  }
}

class _SixMonthTrendChart extends StatelessWidget {
  const _SixMonthTrendChart({
    required this.counts,
    required this.revenue,
  });

  final List<int> counts;
  final List<double> revenue;

  static const _months = ["Jan '26", "Feb '26", "Mar '26", "Apr '26", "May '26", "Jun '26"];

  @override
  Widget build(BuildContext context) {
    final countValues = counts.length >= 6 ? counts.take(6).toList() : List<int>.filled(6, 0);
    final revenueValues = revenue.length >= 6 ? revenue.take(6).toList() : List<double>.filled(6, 0);
    final maxCount = countValues.isEmpty ? 1 : countValues.reduce((a, b) => a > b ? a : b).clamp(1, 999);
    final maxRevenue = revenueValues.isEmpty
        ? 1.0
        : revenueValues.reduce((a, b) => a > b ? a : b).clamp(1.0, 999999.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Six-month performance trend',
          style: GoogleFonts.poppins(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AdminLayout.greenTitle,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          'column height: all reservations; line: confirmed revenue (PHP)',
          style: GoogleFonts.poppins(
            fontSize: 12,
            color: Colors.grey.shade600,
          ),
        ),
        const SizedBox(height: 24),
        SizedBox(
          height: 140,
          child: Stack(
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 6; i++)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        children: [
                          if (countValues[i] > 0)
                            Container(
                              width: 28,
                              height: (countValues[i] / maxCount) * 90,
                              decoration: BoxDecoration(
                                color: Colors.grey.shade700,
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(3),
                                ),
                              ),
                            ),
                          const SizedBox(height: 8),
                          Text(
                            _months[i],
                            style: GoogleFonts.poppins(
                              fontSize: 10,
                              color: Colors.grey.shade700,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: CustomPaint(
                  size: const Size(double.infinity, 100),
                  painter: _RevenueLinePainter(
                    values: revenueValues,
                    maxValue: maxRevenue,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _RevenueLinePainter extends CustomPainter {
  _RevenueLinePainter({required this.values, required this.maxValue});

  final List<double> values;
  final double maxValue;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF1565C0)
      ..strokeWidth = 2
      ..style = PaintingStyle.stroke;

    final dotPaint = Paint()
      ..color = const Color(0xFF1565C0)
      ..style = PaintingStyle.fill;

    if (values.length < 2) return;

    final step = size.width / (values.length - 1);
    final path = Path();

    for (var i = 0; i < values.length; i++) {
      final x = i * step;
      final y = size.height - (values[i] / maxValue) * (size.height - 8);
      if (i == 0) {
        path.moveTo(x, y);
      } else {
        path.lineTo(x, y);
      }
      canvas.drawCircle(Offset(x, y), 3, dotPaint);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant _RevenueLinePainter oldDelegate) =>
      oldDelegate.values != values;
}

class _StatusRow extends StatelessWidget {
  const _StatusRow({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Text(
            label,
            style: GoogleFonts.poppins(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: AppColors.dark,
            ),
          ),
          const Spacer(),
          AdminPinkButton(
            label: 'Show details',
            compact: true,
            onPressed: () {},
          ),
        ],
      ),
    );
  }
}

class _AnalyticsStatCard extends StatelessWidget {
  const _AnalyticsStatCard({
    required this.width,
    required this.value,
    required this.label,
  });

  final double width;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        decoration: BoxDecoration(
          color: AdminLayout.statPinkBg,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: AppColors.pink.withValues(alpha: 0.25)),
        ),
        child: Column(
          children: [
            Text(
              value,
              style: GoogleFonts.poppins(
                fontSize: 42,
                fontWeight: FontWeight.w700,
                color: AppColors.pink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              label,
              textAlign: TextAlign.center,
              style: GoogleFonts.poppins(
                fontSize: 13,
                color: Colors.grey.shade700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
