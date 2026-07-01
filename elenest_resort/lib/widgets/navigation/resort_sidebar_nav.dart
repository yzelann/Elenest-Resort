import 'package:flutter/material.dart';

import '../../core/utils/responsive.dart';
import '../../utils/constants.dart';
import '../resort_logo.dart';

/// Desktop / tablet sidebar — mirrors the floating bottom nav from the Figma design.
class ResortSidebarNav extends StatelessWidget {
  const ResortSidebarNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
    required this.onNavigate,
    required this.onHome,
  });

  final int currentIndex;
  final ValueChanged<int> onChanged;
  final void Function(String title) onNavigate;
  final VoidCallback onHome;

  static const _navItems = [
    _SidebarItem(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
      index: 0,
    ),
    _SidebarItem(
      label: 'Explore',
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore_rounded,
      index: 2,
    ),
    _SidebarItem(
      label: 'Reviews',
      icon: Icons.star_outline_rounded,
      selectedIcon: Icons.star_rounded,
      index: 3,
    ),
    _SidebarItem(
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
      index: 4,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final width = context.responsive(mobile: 72.0, tablet: 240.0, desktop: 260.0);
    final expanded = width >= 200;

    return Material(
      color: Colors.white,
      elevation: 8,
      shadowColor: AppColors.pink.withValues(alpha: 0.08),
      child: SizedBox(
        width: width,
        child: SafeArea(
          child: Column(
            crossAxisAlignment:
                expanded ? CrossAxisAlignment.stretch : CrossAxisAlignment.center,
            children: [
              Padding(
                padding: EdgeInsets.fromLTRB(
                  expanded ? 20 : 12,
                  24,
                  expanded ? 20 : 12,
                  16,
                ),
                child: expanded
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.centerLeft,
                            child: ResortLogo(
                              height: 44,
                              maxWidth: width - 40,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            AppStrings.appName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(
                                  color: AppColors.pink,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            AppStrings.location,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11,
                              height: 1.35,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      )
                    : const ResortLogo(height: 32, maxWidth: 48),
              ),
              if (expanded)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: _BookSidebarButton(
                    selected: currentIndex == 1,
                    onTap: () => onChanged(1),
                  ),
                )
              else
                _BookSidebarIcon(
                  selected: currentIndex == 1,
                  onTap: () => onChanged(1),
                ),
              const SizedBox(height: 12),
              ..._navItems.map(
                (item) => _SidebarNavTile(
                  item: item,
                  expanded: expanded,
                  selected: currentIndex == item.index,
                  onTap: () => onChanged(item.index),
                ),
              ),
              const Spacer(),
              if (expanded) ...[
                const Divider(height: 1, indent: 16, endIndent: 16),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Column(
                    children: drawerItems
                        .where((item) => item != 'Home' && item != 'Book Now')
                        .map(
                          (item) => Material(
                            color: Colors.transparent,
                            child: ListTile(
                              dense: true,
                              leading: Icon(
                                _drawerIcon(item),
                                color: AppColors.pink,
                                size: 20,
                              ),
                              title: Text(
                                item,
                                style: const TextStyle(fontSize: 13),
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              onTap: () => onNavigate(item),
                            ),
                          ),
                        )
                        .toList(),
                  ),
                ),
              ],
              Material(
                color: Colors.transparent,
                child: ListTile(
                  dense: !expanded,
                  leading: const Icon(Icons.home_outlined, color: AppColors.green),
                  title: expanded ? const Text('Back to top') : null,
                  onTap: onHome,
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  IconData _drawerIcon(String item) {
    switch (item) {
      case 'About Us':
        return Icons.info_outline;
      case 'Reviews':
        return Icons.star_outline;
      case 'Facilities':
        return Icons.hotel;
      case "FAQ's":
        return Icons.help_outline;
      case 'Activities':
        return Icons.directions_run;
      case 'Contact Us':
        return Icons.mail_outline;
      default:
        return Icons.arrow_forward_ios;
    }
  }
}

class _SidebarItem {
  const _SidebarItem({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.index,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final int index;
}

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.item,
    required this.expanded,
    required this.selected,
    required this.onTap,
  });

  final _SidebarItem item;
  final bool expanded;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.pink : Colors.grey.shade700;

    if (!expanded) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: IconButton(
          tooltip: item.label,
          onPressed: onTap,
          icon: Icon(
            selected ? item.selectedIcon : item.icon,
            color: color,
          ),
          style: IconButton.styleFrom(
            backgroundColor: selected
                ? AppColors.pink.withValues(alpha: 0.12)
                : Colors.transparent,
          ),
        ),
      );
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
      child: Material(
        color: selected
            ? AppColors.pink.withValues(alpha: 0.1)
            : Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Row(
              children: [
                Icon(
                  selected ? item.selectedIcon : item.icon,
                  color: color,
                  size: 22,
                ),
                const SizedBox(width: 12),
                Text(
                  item.label,
                  style: TextStyle(
                    color: color,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _BookSidebarButton extends StatelessWidget {
  const _BookSidebarButton({
    required this.selected,
    required this.onTap,
  });

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: selected ? 6 : 4,
      shadowColor: AppColors.pink.withValues(alpha: 0.3),
      color: selected ? AppColors.green : AppColors.pink,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.calendar_month_rounded, color: Colors.white),
              const SizedBox(width: 10),
              Text(
                'Book Now',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookSidebarIcon extends StatelessWidget {
  const _BookSidebarIcon({
    required this.selected,
    required this.onTap,
  });

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 4,
      shadowColor: AppColors.pink.withValues(alpha: 0.3),
      color: selected ? AppColors.green : AppColors.pink,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: const SizedBox(
          width: 48,
          height: 48,
          child: Icon(Icons.calendar_month_rounded, color: Colors.white),
        ),
      ),
    );
  }
}
