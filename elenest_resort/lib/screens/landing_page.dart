import 'package:flutter/material.dart';

import '../core/utils/responsive.dart';
import '../models/user_role.dart';
import '../utils/constants.dart';
import '../widgets/hero_slider.dart';
import '../widgets/layout/responsive_content.dart';
import '../widgets/resort_logo.dart';

/// Public landing — role login entry points and compact resort preview.
class LandingPage extends StatelessWidget {
  const LandingPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: ResponsiveContent(
          padding: EdgeInsets.zero,
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.contentHorizontalPadding,
                    vertical: 8,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ResortLogo(
                        height: 40,
                        maxWidth: context.screenWidth -
                            (context.contentHorizontalPadding * 2),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        AppStrings.appName,
                        style: Theme.of(context).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: AppColors.pink,
                            ),
                      ),
                      Text(
                        AppStrings.location,
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.grey.shade600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: HeroSlider(
                  onReadMore: () => _open(context, AppRoleRoutes.customerLogin),
                  onContact: () => Navigator.pushNamed(
                    context,
                    AppRoleRoutes.customerLogin,
                  ),
                ),
              ),
              SliverPadding(
                padding: EdgeInsets.symmetric(
                  horizontal: context.contentHorizontalPadding,
                  vertical: 12,
                ),
                sliver: SliverToBoxAdapter(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Your nature escape in Mataasnakahoy',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        AppStrings.aboutDescription,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(height: 1.4, fontSize: 13),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => _open(context, AppRoleRoutes.customerLogin),
                        icon: const Icon(Icons.calendar_month),
                        label: const Text('RESERVE YOUR STAY'),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Text(
                        'Staff & Management Access',
                        style: Theme.of(context).textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      const SizedBox(height: 8),
                      _StaffLoginGrid(
                        onRole: (role) => Navigator.pushNamed(context, role.loginRoute),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _open(BuildContext context, String route) {
    Navigator.pushNamed(context, route);
  }
}

class _StaffLoginGrid extends StatelessWidget {
  const _StaffLoginGrid({required this.onRole});

  final void Function(UserRole role) onRole;

  @override
  Widget build(BuildContext context) {
    final roles = [
      UserRole.receptionist,
      UserRole.manager,
      UserRole.admin,
    ];

    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: roles.map((role) {
        return SizedBox(
          width: context.isMobile
              ? (MediaQuery.sizeOf(context).width - 40) / 2 - 4
              : 160,
          child: OutlinedButton.icon(
            onPressed: () => onRole(role),
            icon: Icon(_iconFor(role), size: 18),
            label: Text('${role.label} Login', style: const TextStyle(fontSize: 12)),
            style: OutlinedButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
        );
      }).toList(),
    );
  }

  IconData _iconFor(UserRole role) {
    switch (role) {
      case UserRole.receptionist:
        return Icons.desk;
      case UserRole.manager:
        return Icons.manage_accounts;
      case UserRole.admin:
        return Icons.admin_panel_settings;
      case UserRole.customer:
        return Icons.person;
    }
  }
}
