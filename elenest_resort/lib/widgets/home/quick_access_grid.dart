import 'package:flutter/material.dart';

import '../../core/utils/responsive.dart';
import '../../utils/constants.dart';

/// 2×2 quick-access grid from the Figma home screen wireframe.
class QuickAccessGrid extends StatelessWidget {
  const QuickAccessGrid({
    super.key,
    required this.onRooms,
    required this.onActivities,
    required this.onBook,
    required this.onReviews,
  });

  final VoidCallback onRooms;
  final VoidCallback onActivities;
  final VoidCallback onBook;
  final VoidCallback onReviews;

  @override
  Widget build(BuildContext context) {
    final columns = context.responsive(mobile: 2, tablet: 4, desktop: 4);
    final items = [
      _QuickAccessItem(
        icon: Icons.bed_outlined,
        label: 'Rooms',
        color: AppColors.pink,
        onTap: onRooms,
      ),
      _QuickAccessItem(
        icon: Icons.directions_run,
        label: 'Activities',
        color: AppColors.green,
        onTap: onActivities,
      ),
      _QuickAccessItem(
        icon: Icons.calendar_month_outlined,
        label: 'Book',
        color: const Color(0xFFB8325E),
        onTap: onBook,
      ),
      _QuickAccessItem(
        icon: Icons.star_outline_rounded,
        label: 'Reviews',
        color: Colors.amber.shade700,
        onTap: onReviews,
      ),
    ];

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.contentHorizontalPadding,
        vertical: 8,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Quick Access',
            style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: AppColors.dark,
                ),
          ),
          const SizedBox(height: 4),
          Text(
            'Jump to rooms, activities, booking, and reviews.',
            style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
          ),
          const SizedBox(height: 12),
          GridView.count(
        crossAxisCount: columns,
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        mainAxisSpacing: 12,
        crossAxisSpacing: 12,
        childAspectRatio: context.responsive(
          mobile: 1.25,
          tablet: 1.35,
          desktop: 1.4,
        ),
        children: items,
          ),
        ],
      ),
    );
  }
}

class _QuickAccessItem extends StatelessWidget {
  const _QuickAccessItem({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      elevation: 2,
      shadowColor: AppColors.pink.withValues(alpha:0.1),
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: color.withValues(alpha: 0.12),
                child: Icon(icon, color: color, size: 24),
              ),
              const SizedBox(height: 8),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
