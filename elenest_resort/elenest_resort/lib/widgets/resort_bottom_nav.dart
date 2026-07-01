import 'package:flutter/material.dart';

import '../core/utils/responsive.dart';
import '../utils/constants.dart';

/// Floating bottom navigation bar — pill active states and elevated Book action.
class ResortBottomNav extends StatelessWidget {
  const ResortBottomNav({
    super.key,
    required this.currentIndex,
    required this.onChanged,
  });

  final int currentIndex;
  final ValueChanged<int> onChanged;

  static const _items = [
    _NavItemData(
      label: 'Home',
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),
    _NavItemData(
      label: 'Explore',
      icon: Icons.explore_outlined,
      selectedIcon: Icons.explore_rounded,
    ),
    _NavItemData(
      label: 'Reviews',
      icon: Icons.star_outline_rounded,
      selectedIcon: Icons.star_rounded,
    ),
    _NavItemData(
      label: 'Profile',
      icon: Icons.person_outline_rounded,
      selectedIcon: Icons.person_rounded,
    ),
  ];

  /// Maps visible nav slots to screen indices (Book sits in the center slot).
  static int screenIndexForNavSlot(int navSlot) {
    if (navSlot < 2) return navSlot;
    if (navSlot == 2) return 1; // Book FAB
    return navSlot - 1;
  }

  static int navSlotForScreenIndex(int screenIndex) {
    if (screenIndex < 2) return screenIndex;
    return screenIndex + 1;
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    final maxWidth = context.responsive(
      mobile: double.infinity,
      tablet: 560.0,
      desktop: 640.0,
    );

    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Padding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, bottomInset > 0 ? 8 : 16),
          child: SizedBox(
            height: 72,
            child: Stack(
              clipBehavior: Clip.none,
              alignment: Alignment.bottomCenter,
              children: [
                Container(
                  height: 64,
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.pink.withValues(alpha: 0.12),
                        blurRadius: 24,
                        offset: const Offset(0, 8),
                      ),
                      BoxShadow(
                        color: Colors.black.withValues(alpha: 0.06),
                        blurRadius: 12,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                          child: _NavButton(
                        item: _items[0],
                        selected: currentIndex == 0,
                        onTap: () => onChanged(0),
                      )),
                      Expanded(
                          child: _NavButton(
                        item: _items[1],
                        selected: currentIndex == 2,
                        onTap: () => onChanged(2),
                      )),
                      const Expanded(child: SizedBox()),
                      Expanded(
                          child: _NavButton(
                        item: _items[2],
                        selected: currentIndex == 3,
                        onTap: () => onChanged(3),
                      )),
                      Expanded(
                          child: _NavButton(
                        item: _items[3],
                        selected: currentIndex == 4,
                        onTap: () => onChanged(4),
                      )),
                    ],
                  ),
                ),
                Positioned(
                  top: 0,
                  child: _BookFab(
                    selected: currentIndex == 1,
                    onTap: () => onChanged(1),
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

class _NavItemData {
  const _NavItemData({
    required this.label,
    required this.icon,
    required this.selectedIcon,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _NavButton extends StatelessWidget {
  const _NavButton({
    required this.item,
    required this.selected,
    required this.onTap,
  });

  final _NavItemData item;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOut,
          margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
          decoration: BoxDecoration(
            color: selected
                ? AppColors.pink.withValues(alpha: 0.12)
                : Colors.transparent,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                selected ? item.selectedIcon : item.icon,
                size: 22,
                color: selected ? AppColors.pink : Colors.grey.shade600,
              ),
              const SizedBox(height: 2),
              Text(
                item.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? AppColors.pink : Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _BookFab extends StatelessWidget {
  const _BookFab({required this.selected, required this.onTap});

  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: selected ? 8 : 6,
      shadowColor: AppColors.pink.withValues(alpha: 0.35),
      color: selected ? AppColors.green : AppColors.pink,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          child: const Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.calendar_month_rounded, color: Colors.white, size: 22),
              Text(
                'Book',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 9,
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
