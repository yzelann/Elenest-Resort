import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// Side drawer for secondary pages — complements bottom navigation.
class AppDrawer extends StatelessWidget {
  const AppDrawer({
    super.key,
    required this.onNavigate,
    required this.onHome,
  });

  final void Function(String title) onNavigate;
  final VoidCallback onHome;

  @override
  Widget build(BuildContext context) {
    return Drawer(
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(24)),
      ),
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          DrawerHeader(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [AppColors.pink, Color(0xFFB8325E)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                Image.asset(
                  AppAssets.logo,
                  height: 48,
                  errorBuilder: (_, __, ___) =>
                      const Icon(Icons.spa, color: Colors.white, size: 40),
                ),
                const SizedBox(height: 12),
                const Text(
                  AppStrings.appName,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  AppStrings.location,
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          ...drawerItems.map((item) {
            return ListTile(
              leading: Icon(_drawerIcon(item), color: AppColors.pink),
              title: Text(item),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
              onTap: () {
                Navigator.pop(context);
                if (item == 'Home') {
                  onHome();
                } else {
                  onNavigate(item);
                }
              },
            );
          }),
        ],
      ),
    );
  }

  IconData _drawerIcon(String item) {
    switch (item) {
      case 'Home':
        return Icons.home_outlined;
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
      case 'Book Now':
        return Icons.calendar_month;
      default:
        return Icons.arrow_forward_ios;
    }
  }
}
