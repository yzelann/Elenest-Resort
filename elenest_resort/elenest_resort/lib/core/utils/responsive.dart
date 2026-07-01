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
        mobile: 16,
        tablet: 24,
        desktop: 32,
      );

  double get bottomNavPadding => useSidebarNav ? 24 : 96;
}
