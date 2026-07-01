import 'package:flutter/material.dart';

/// Breakpoints aligned with the Figma mobile-first navigation redesign.
class AppBreakpoints {
  static const double mobile = 600;
  static const double tablet = 900;
  static const double desktop = 1200;
  static const double contentMaxWidth = 1140;
}

extension ResponsiveContext on BuildContext {
  double get screenWidth => MediaQuery.sizeOf(this).width;

  bool get isMobile => screenWidth < AppBreakpoints.mobile;
  bool get isTablet =>
      screenWidth >= AppBreakpoints.mobile &&
      screenWidth < AppBreakpoints.desktop;
  bool get isDesktop => screenWidth >= AppBreakpoints.desktop;
  bool get useSidebarNav => screenWidth >= AppBreakpoints.tablet;

  T responsive<T>({
    required T mobile,
    T? tablet,
    required T desktop,
  }) {
    if (isDesktop) return desktop;
    if (isTablet) return tablet ?? mobile;
    return mobile;
  }

  double get contentHorizontalPadding => responsive(
        mobile: 12,
        tablet: 16,
        desktop: 20,
      );

  double get sectionVerticalPadding => responsive(mobile: 12, tablet: 16, desktop: 16);

  double get bottomNavPadding {
    if (useSidebarNav) return 12;
    final bottomInset = MediaQuery.paddingOf(this).bottom;
    // Floating nav stack (68) + outer padding + small content gap.
    return 68 + (bottomInset > 0 ? 8 : 12) + 8;
  }
}
