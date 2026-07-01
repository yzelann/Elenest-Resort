import 'dart:async';

import 'package:flutter/material.dart';

import '../core/utils/responsive.dart';
import '../services/api_service.dart';
import '../services/realtime_sync_service.dart';
import '../utils/constants.dart';
import '../utils/feature_routes.dart';
import '../widgets/about_section.dart';
import '../widgets/app_drawer.dart';
import '../widgets/booking_form.dart';
import '../widgets/contact_section.dart';
import '../widgets/facilities_section.dart';
import '../widgets/gallery_section.dart';
import '../widgets/hero_slider.dart';
import '../widgets/home/quick_access_grid.dart';
import '../widgets/layout/responsive_content.dart';
import '../widgets/navigation/resort_sidebar_nav.dart';
import '../widgets/notifications/customer_notifications_panel.dart';
import '../widgets/policies_section.dart';
import '../widgets/resort_bottom_nav.dart';
import '../widgets/resort_logo.dart';
import '../widgets/reviews_section.dart';
import '../widgets/updates_section.dart';
import '../widgets/resort/resort_content_scope.dart';
import 'booking.dart';
import 'explore_screen.dart';
import 'feedback.dart';
import 'profile.dart';

/// Main app shell — responsive navigation for web, tablet, and mobile.
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  int _unreadNotifications = 0;
  final _homeScrollController = ScrollController();
  StreamSubscription<void>? _notificationSub;

  static const _titles = ['Home', 'Book', 'Explore', 'Reviews', 'Profile'];

  @override
  void initState() {
    super.initState();
    _refreshNotificationBadge();
    _notificationSub =
        RealtimeSyncService.instance.subscribeNotifications(_refreshNotificationBadge);
  }

  @override
  void dispose() {
    _notificationSub?.cancel();
    _homeScrollController.dispose();
    super.dispose();
  }

  Future<void> _refreshNotificationBadge() async {
    if (!ApiService.instance.isLoggedIn) {
      if (mounted) setState(() => _unreadNotifications = 0);
      return;
    }
    final count = await ApiService.instance.getUnreadNotificationCount();
    if (mounted) setState(() => _unreadNotifications = count);
  }

  Future<void> _openNotifications() async {
    if (!ApiService.instance.isLoggedIn) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to view your notifications')),
      );
      return;
    }
    await CustomerNotificationsPanel.show(context);
    await _refreshNotificationBadge();
  }

  void _openPage(String title) {
    if (title == 'Home') {
      _goHome();
      return;
    }
    if (title == 'Book Now') {
      _setTab(1);
      return;
    }
    if (title == 'Reviews') {
      _setTab(3);
      return;
    }

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => FeatureRoutes.screenFor(
          title,
          onBook: () => _setTab(1),
        ),
      ),
    );
  }

  void _goHome() {
    setState(() => _currentIndex = 0);
    _scrollHomeToTop();
  }

  void _scrollHomeToTop() {
    if (_homeScrollController.hasClients) {
      _homeScrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 400),
        curve: Curves.easeOut,
      );
    }
  }

  void _setTab(int index) => setState(() => _currentIndex = index);

  @override
  Widget build(BuildContext context) {
    final useSidebar = context.useSidebarNav;

    final screens = [
      HomePageContent(
        scrollController: _homeScrollController,
        onNavigate: _openPage,
        onBook: () => _setTab(1),
        onExplore: () => _setTab(2),
        onReviews: () => _setTab(3),
        showHeroChrome: !useSidebar,
        onNotification: _openNotifications,
        unreadNotifications: _unreadNotifications,
      ),
      const BookingScreen(),
      ExploreScreen(
        onBook: () => _setTab(1),
        onNavigate: _openPage,
      ),
      const FeedbackScreen(),
      const ProfileScreen(),
    ];

    final body = IndexedStack(
      index: _currentIndex,
      children: screens,
    );

    if (useSidebar) {
      return ResortContentHost(
        child: Scaffold(
          backgroundColor: AppColors.surface,
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ResortSidebarNav(
                currentIndex: _currentIndex,
                onChanged: _setTab,
                onNavigate: _openPage,
                onHome: _goHome,
              ),
              Expanded(
                child: Column(
                  children: [
                    _ShellAppBar(
                      title: _currentIndex == 0
                          ? AppStrings.appName
                          : _titles[_currentIndex],
                      showNotification: _currentIndex == 0,
                      showMenu: false,
                      unreadNotifications: _unreadNotifications,
                      onNotification: _openNotifications,
                    ),
                    Expanded(child: body),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return ResortContentHost(
      child: Scaffold(
        backgroundColor: AppColors.surface,
        extendBody: true,
        drawer: AppDrawer(onNavigate: _openPage, onHome: _goHome),
        appBar: _currentIndex == 0
            ? null
            : _ShellAppBar(
                title: _titles[_currentIndex],
                showNotification: false,
                showMenu: true,
              ),
        body: body,
        bottomNavigationBar: ResortBottomNav(
          currentIndex: _currentIndex,
          onChanged: _setTab,
        ),
      ),
    );
  }
}

class _ShellAppBar extends StatelessWidget implements PreferredSizeWidget {
  const _ShellAppBar({
    required this.title,
    required this.showNotification,
    required this.showMenu,
    this.unreadNotifications = 0,
    this.onNotification,
  });

  final String title;
  final bool showNotification;
  final bool showMenu;
  final int unreadNotifications;
  final VoidCallback? onNotification;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.pink,
      foregroundColor: Colors.white,
      elevation: 0,
      automaticallyImplyLeading: showMenu,
      title: Row(
        children: [
          const ResortLogo(height: 28, maxWidth: 120, tintWhite: true),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 17),
            ),
          ),
        ],
      ),
      actions: [
        if (showNotification)
          _NotificationIconButton(
            unreadCount: unreadNotifications,
            onPressed: onNotification,
          ),
      ],
    );
  }
}

class _NotificationIconButton extends StatelessWidget {
  const _NotificationIconButton({
    required this.unreadCount,
    this.onPressed,
  });

  final int unreadCount;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          icon: const Icon(Icons.notifications_none_rounded),
          onPressed: onPressed,
        ),
        if (unreadCount > 0)
          Positioned(
            right: 8,
            top: 8,
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: Text(
                unreadCount > 9 ? '9+' : '$unreadCount',
                style: const TextStyle(
                  color: AppColors.pink,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// Homepage scroll content — hero, quick access, booking, about, and footer.
class HomePageContent extends StatelessWidget {
  const HomePageContent({
    super.key,
    required this.scrollController,
    required this.onNavigate,
    required this.onBook,
    required this.onExplore,
    required this.onReviews,
    this.showHeroChrome = false,
    this.onNotification,
    this.unreadNotifications = 0,
  });

  final ScrollController scrollController;
  final void Function(String title) onNavigate;
  final VoidCallback onBook;
  final VoidCallback onExplore;
  final VoidCallback onReviews;
  final bool showHeroChrome;
  final VoidCallback? onNotification;
  final int unreadNotifications;

  @override
  Widget build(BuildContext context) {
    final bottomPadding = context.bottomNavPadding;

    return SingleChildScrollView(
      controller: scrollController,
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: ResponsiveContent(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            Builder(
              builder: (context) {
                return HeroSlider(
                  showTopChrome: showHeroChrome,
                  onMenu: showHeroChrome
                      ? () => Scaffold.of(context).openDrawer()
                      : null,
                  onNotification: onNotification,
                  notificationCount: unreadNotifications,
                  onReadMore: () => onNavigate('About Us'),
                  onContact: () => onNavigate('Contact Us'),
                );
              },
            ),
            QuickAccessGrid(
              onRooms: () => onNavigate('Facilities'),
              onActivities: () => onNavigate('Activities'),
              onBook: onBook,
              onReviews: onReviews,
            ),
            BookingForm(onCheckAvailability: onBook),
            AboutSection(onAboutUs: () => onNavigate('About Us')),
            const _StatsSection(),
            FacilitiesSection(
              onBook: onBook,
              onInquire: () => onNavigate('Contact Us'),
            ),
            const GallerySection(),
            PoliciesSection(onViewAll: () => onNavigate('Policies')),
            const ReviewsSection(),
            const UpdatesSection(),
            const ContactSection(),
            _Footer(onLinkTap: onNavigate),
          ],
        ),
      ),
    );
  }
}

class _StatsSection extends StatelessWidget {
  const _StatsSection();

  @override
  Widget build(BuildContext context) {
    final columns = context.responsive(mobile: 2, tablet: 4, desktop: 4);

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.contentHorizontalPadding,
        vertical: 8,
      ),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 12),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final itemWidth = (constraints.maxWidth - (columns - 1) * 8) / columns;
              return Wrap(
                spacing: 8,
                runSpacing: 16,
                children: resortStats.map((stat) {
                  return SizedBox(
                    width: itemWidth,
                    child: Column(
                      children: [
                        Text(
                          stat.value,
                          style: const TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.bold,
                            color: AppColors.pink,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          width: 40,
                          height: 2,
                          color: AppColors.green,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          stat.label,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade700,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Footer extends StatelessWidget {
  const _Footer({required this.onLinkTap});

  final void Function(String title) onLinkTap;

  @override
  Widget build(BuildContext context) {
    final isWide = context.isDesktop;

    return Container(
      color: AppColors.dark,
      padding: const EdgeInsets.fromLTRB(20, 32, 20, 16),
      child: isWide
          ? Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  flex: 2,
                  child: const _FooterAbout(),
                ),
                Expanded(child: _FooterLinks(onLinkTap: onLinkTap)),
                Expanded(child: _FooterContact()),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _FooterAbout(),
                const SizedBox(height: 24),
                _FooterLinks(onLinkTap: onLinkTap),
                const SizedBox(height: 20),
                _FooterContact(),
              ],
            ),
    );
  }
}

class _FooterAbout extends StatelessWidget {
  const _FooterAbout();

  @override
  Widget build(BuildContext context) {
    final content = ResortContentScope.dataOf(context);
    final blurb = content?.description ??
        'Elenest Resort is your sanctuary of relaxation, offering a perfect blend of comfort, nature, and exceptional service. Experience tranquility like never before.';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          blurb,
          style: const TextStyle(color: Colors.white70, height: 1.5),
        ),
        const SizedBox(height: 16),
        Row(
          children: [
            _SocialIcon(Icons.facebook, () {}),
            _SocialIcon(Icons.camera_alt, () {}),
            _SocialIcon(Icons.alternate_email, () {}),
            _SocialIcon(Icons.play_circle_outline, () {}),
          ],
        ),
      ],
    );
  }
}

class _FooterLinks extends StatelessWidget {
  const _FooterLinks({required this.onLinkTap});

  final void Function(String title) onLinkTap;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Links',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        ...['Our Story', 'About Us', 'Contact Us', 'Services', 'Privacy Policy']
            .map(
          (link) => InkWell(
            onTap: () => onLinkTap(link),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Text(link, style: const TextStyle(color: Colors.white70)),
            ),
          ),
        ),
      ],
    );
  }
}

class _FooterContact extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final content = ResortContentScope.dataOf(context);
    final location = content?.location ?? AppStrings.location;
    final phone = content?.phone ?? AppStrings.phone;
    final email = content?.email ?? AppStrings.email;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'Contact Us',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 16,
          ),
        ),
        const SizedBox(height: 8),
        const Text(
          'We\'re here to assist you with bookings and inquiries. Feel free to reach out anytime.',
          style: TextStyle(color: Colors.white70, height: 1.4),
        ),
        const SizedBox(height: 12),
        _FooterRow(Icons.location_on, location),
        _FooterRow(Icons.phone, phone),
        _FooterRow(Icons.email, email),
        const SizedBox(height: 20),
        Center(
          child: Text(
            'Copyright © 2026 Elenest Resort. All Rights Reserved.',
            style: TextStyle(
              color: Colors.white.withValues(alpha:0.5),
              fontSize: 12,
            ),
            textAlign: TextAlign.center,
          ),
        ),
      ],
    );
  }
}

class _SocialIcon extends StatelessWidget {
  const _SocialIcon(this.icon, this.onTap);

  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 12),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(20),
        child: CircleAvatar(
          radius: 20,
          backgroundColor: Colors.white.withValues(alpha:0.12),
          child: Icon(icon, color: Colors.white, size: 20),
        ),
      ),
    );
  }
}

class _FooterRow extends StatelessWidget {
  const _FooterRow(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Icon(icon, color: AppColors.pink, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: const TextStyle(color: Colors.white70)),
          ),
        ],
      ),
    );
  }
}

/// Legacy export — redirects to [MainShell] for compatibility.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) => const MainShell();
}
