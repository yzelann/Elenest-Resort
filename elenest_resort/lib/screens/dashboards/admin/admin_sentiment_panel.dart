import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/utils/responsive.dart';
import '../../../utils/constants.dart';
import 'admin_shared.dart';

class AdminSentimentPanel extends StatefulWidget {
  const AdminSentimentPanel({
    required this.reviews,
    required this.totalReviews,
  });

  final List<Map<String, dynamic>> reviews;
  final int totalReviews;

  @override
  State<AdminSentimentPanel> createState() => _AdminSentimentPanelState();
}

class _AdminSentimentPanelState extends State<AdminSentimentPanel> {
  int _chartGranularity = 0; // 0 monthly, 1 weekly, 2 daily

  @override
  Widget build(BuildContext context) {
    final twoColumns = context.screenWidth >= AppBreakpoints.tablet;
    final sentiment = _computeSentiment(widget.reviews);
    final total = widget.totalReviews == 0 ? 1 : widget.totalReviews;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Guest sentiment analysis',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 28,
                  fontWeight: FontWeight.w700,
                  color: AppColors.pink,
                ),
              ),
              const SizedBox(height: 24),
              LayoutBuilder(
                builder: (context, constraints) {
                  if (!twoColumns) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _AggregateSection(
                          positive: sentiment.positive,
                          negative: sentiment.negative,
                          neutral: sentiment.neutral,
                          total: widget.totalReviews,
                        ),
                        const SizedBox(height: 24),
                        _RecentCommentsSection(reviews: widget.reviews),
                      ],
                    );
                  }
                  final gap = 28.0;
                  final colWidth = (constraints.maxWidth - gap) / 2;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: colWidth,
                        child: _AggregateSection(
                          positive: sentiment.positive,
                          negative: sentiment.negative,
                          neutral: sentiment.neutral,
                          total: widget.totalReviews,
                        ),
                      ),
                      SizedBox(width: gap),
                      SizedBox(
                        width: colWidth,
                        child: _RecentCommentsSection(reviews: widget.reviews),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        AdminPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const AdminStatusBadge(
                label: 'AUTOMATED INSIGHTS',
                background: Color(0xFFEDE7F6),
                foreground: Color(0xFF5E35B1),
              ),
              const SizedBox(height: 12),
              Text(
                'Recommendations',
                style: GoogleFonts.playfairDisplay(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: AdminLayout.greenTitle,
                ),
              ),
              const SizedBox(height: 16),
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.grey.shade300),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.grey.shade400),
                      ),
                      child: Icon(Icons.remove, size: 16, color: Colors.grey.shade600),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'This period',
                            style: GoogleFonts.poppins(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: AppColors.dark,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'All reviews in this interval are moderate or higher—no area-specific '
                            'improvement themes were added. Widen the date range if you need a broader sample.',
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              color: Colors.grey.shade700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          AdminPinkButton(
                            label: 'Accept recommendation',
                            compact: true,
                            onPressed: () {},
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Accept records your acknowledgment. Confirm priorities with your team before you commit budget or staffing.',
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontStyle: FontStyle.italic,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 28),
        AdminPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Composition over time',
                          style: GoogleFonts.playfairDisplay(
                            fontSize: 22,
                            fontWeight: FontWeight.w700,
                            color: AdminLayout.greenTitle,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Rolling six-month series by calendar month. Bars stack positive, negative, and neutral segments (see legend).',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  _GranularityToggle(
                    selected: _chartGranularity,
                    onChanged: (v) => setState(() => _chartGranularity = v),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              _StackedBarChart(
                positiveCount: sentiment.positive,
                negativeCount: sentiment.negative,
                neutralCount: sentiment.neutral,
                total: total,
              ),
            ],
          ),
        ),
      ],
    );
  }

  ({int positive, int negative, int neutral}) _computeSentiment(
    List<Map<String, dynamic>> reviews,
  ) {
    var positive = 0;
    var negative = 0;
    var neutral = 0;

    for (final review in reviews) {
      final rating = (review['rating'] as num?)?.toDouble() ?? 0;
      if (rating >= 4) {
        positive++;
      } else if (rating <= 2) {
        negative++;
      } else {
        neutral++;
      }
    }

    return (positive: positive, negative: negative, neutral: neutral);
  }
}

class _AggregateSection extends StatelessWidget {
  const _AggregateSection({
    required this.positive,
    required this.negative,
    required this.neutral,
    required this.total,
  });

  final int positive;
  final int negative;
  final int neutral;
  final int total;

  @override
  Widget build(BuildContext context) {
    final scope = total == 0 ? 0 : total;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Aggregate distribution',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AdminLayout.greenTitle,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          'Positive: 4–5 stars   Negative: 1–2 stars   Neutral: 3 stars',
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade700),
        ),
        Text(
          'Interval scope: $scope of $scope total reviews.',
          style: GoogleFonts.poppins(fontSize: 12, color: Colors.grey.shade700),
        ),
        const SizedBox(height: 16),
        _SentimentBar(
          label: 'Positive',
          percent: total == 0 ? 0 : (positive / total * 100).round(),
          color: const Color(0xFF1B5E20),
        ),
        const SizedBox(height: 14),
        _SentimentBar(
          label: 'Negative',
          percent: total == 0 ? 0 : (negative / total * 100).round(),
          color: const Color(0xFFC62828),
        ),
        const SizedBox(height: 14),
        _SentimentBar(
          label: 'Neutral',
          percent: total == 0 ? 0 : (neutral / total * 100).round(),
          color: Colors.grey.shade500,
        ),
      ],
    );
  }
}

class _SentimentBar extends StatelessWidget {
  const _SentimentBar({
    required this.label,
    required this.percent,
    required this.color,
  });

  final String label;
  final int percent;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: GoogleFonts.poppins(
            fontSize: 14,
            fontWeight: FontWeight.w600,
            color: AppColors.dark,
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            AdminPinkButton(label: 'Details', compact: true, onPressed: () {}),
            const SizedBox(width: 12),
            Expanded(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: LinearProgressIndicator(
                  value: percent / 100,
                  minHeight: 10,
                  backgroundColor: Colors.grey.shade200,
                  color: color,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$percent%',
              style: GoogleFonts.poppins(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.dark,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _RecentCommentsSection extends StatelessWidget {
  const _RecentCommentsSection({required this.reviews});

  final List<Map<String, dynamic>> reviews;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Recent guest comments',
          style: GoogleFonts.poppins(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: AdminLayout.greenTitle,
          ),
        ),
        const SizedBox(height: 16),
        if (reviews.isEmpty)
          Text(
            'No reviews yet.',
            style: GoogleFonts.poppins(fontSize: 13, color: Colors.grey.shade600),
          )
        else
          for (final review in reviews)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.grey.shade200,
                    backgroundImage: NetworkImage(
                      review['image_url'] as String? ?? AppNetworkImages.about,
                    ),
                    onBackgroundImageError: (_, _) {},
                    child: Icon(Icons.person, size: 18, color: Colors.grey.shade500),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _StarRow(rating: (review['rating'] as num?)?.toDouble() ?? 0),
                        const SizedBox(height: 2),
                        Text(
                          '"${review['comment'] as String? ?? ''}"',
                          style: GoogleFonts.poppins(
                            fontSize: 13,
                            color: AppColors.dark,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }
}

class _StarRow extends StatelessWidget {
  const _StarRow({required this.rating});

  final double rating;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: List.generate(
        5,
        (i) => Icon(
          Icons.star,
          size: 14,
          color: i < rating.round() ? AppColors.dark : Colors.grey.shade300,
        ),
      ),
    );
  }
}

class _GranularityToggle extends StatelessWidget {
  const _GranularityToggle({
    required this.selected,
    required this.onChanged,
  });

  final int selected;
  final ValueChanged<int> onChanged;

  static const _labels = ['Monthly', 'Weekly', 'Daily'];

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 6,
      children: [
        for (var i = 0; i < _labels.length; i++)
          InkWell(
            onTap: () => onChanged(i),
            borderRadius: BorderRadius.circular(6),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: selected == i ? AppColors.pink : Colors.white,
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: AppColors.pink),
              ),
              child: Text(
                _labels[i],
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: selected == i ? Colors.white : AppColors.pink,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _StackedBarChart extends StatelessWidget {
  const _StackedBarChart({
    required this.positiveCount,
    required this.negativeCount,
    required this.neutralCount,
    required this.total,
  });

  final int positiveCount;
  final int negativeCount;
  final int neutralCount;
  final int total;

  static const _months = ["Jan '26", "Feb '26", "Mar '26", "Apr '26", "May '26", "Jun '26"];

  @override
  Widget build(BuildContext context) {
    final maxY = [positiveCount + negativeCount + neutralCount, 4].reduce((a, b) => a > b ? a : b);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey.shade300),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _LegendDot(color: const Color(0xFF007D54), label: 'Positive'),
              const SizedBox(width: 12),
              _LegendDot(color: const Color(0xFFC62828), label: 'Negative'),
              const SizedBox(width: 12),
              _LegendDot(color: Colors.grey.shade500, label: 'Neutral'),
              const Spacer(),
              Text(
                'Unique counts per series',
                style: GoogleFonts.poppins(
                  fontSize: 10,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 180,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    for (var i = maxY; i >= 0; i -= (maxY / 4).ceil().clamp(1, 999))
                      Text(
                        '$i',
                        style: GoogleFonts.poppins(fontSize: 10, color: Colors.grey.shade600),
                      ),
                  ],
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      for (var i = 0; i < 6; i++)
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.end,
                              children: [
                                if (i == 5 && positiveCount > 0)
                                  Container(
                                    width: double.infinity,
                                    height: (positiveCount / maxY) * 140,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF007D54),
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
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          color: color,
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: GoogleFonts.poppins(fontSize: 11, color: Colors.grey.shade700),
        ),
      ],
    );
  }
}
