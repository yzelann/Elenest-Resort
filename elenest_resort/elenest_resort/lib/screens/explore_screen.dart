import 'package:flutter/material.dart';

import '../core/utils/responsive.dart';
import '../utils/constants.dart';
import '../widgets/facilities_section.dart';
import '../widgets/gallery_section.dart';
import '../widgets/layout/responsive_content.dart';
import '../widgets/policies_section.dart';
/// Explore tab — facilities, gallery, and quick links.
class ExploreScreen extends StatelessWidget {
  const ExploreScreen({
    super.key,
    required this.onBook,
    required this.onNavigate,
  });

  final VoidCallback onBook;
  final void Function(String title) onNavigate;

  @override
  Widget build(BuildContext context) {
    return ResponsiveContent(
      padding: EdgeInsets.zero,
      child: ListView(
        padding: EdgeInsets.only(bottom: context.bottomNavPadding),
        children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
          child: Text(
            'Explore Elenest',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                  color: AppColors.green,
                ),
          ),
        ),
        const SizedBox(height: 4),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Discover rooms, cottages, event halls, and resort amenities.',
            style: TextStyle(color: Colors.grey.shade700, height: 1.4),
          ),
        ),
        const SizedBox(height: 16),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _QuickLink(
                icon: Icons.hotel,
                label: 'Facilities',
                onTap: () => onNavigate('Facilities'),
              ),
              _QuickLink(
                icon: Icons.directions_run,
                label: 'Activities',
                onTap: () => onNavigate('Activities'),
              ),
              _QuickLink(
                icon: Icons.help_outline,
                label: "FAQ's",
                onTap: () => onNavigate("FAQ's"),
              ),
              _QuickLink(
                icon: Icons.mail_outline,
                label: 'Contact',
                onTap: () => onNavigate('Contact Us'),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        FacilitiesSection(onBook: onBook, onInquire: () => onNavigate('Contact Us')),
        const GallerySection(),
        PoliciesSection(onViewAll: () => onNavigate('Policies')),
        ],
      ),
    );
  }
}

class _QuickLink extends StatelessWidget {
  const _QuickLink({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      elevation: 1,
      shadowColor: AppColors.pink.withValues(alpha: 0.08),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Container(
          width: (MediaQuery.sizeOf(context).width - 52) / 2,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.pink.withValues(alpha: 0.1),
                child: Icon(icon, color: AppColors.pink, size: 20),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey.shade400),
            ],
          ),
        ),
      ),
    );
  }
}
