import 'package:flutter/material.dart';

import '../screens/feature_screens.dart';
import '../screens/placeholder_screen.dart';
import '../widgets/resort/resort_content_scope.dart';

/// Maps drawer / footer labels to full feature screens.
class FeatureRoutes {
  FeatureRoutes._();

  static Widget screenFor(
    String title, {
    VoidCallback? onBook,
  }) {
    final screen = switch (title) {
      'About Us' => AboutUsScreen(onBook: onBook),
      'Our Story' => const OurStoryScreen(),
      'Facilities' => FacilitiesScreen(onBook: onBook),
      "FAQ's" => const FaqScreen(),
      'Activities' => const ActivitiesScreen(),
      'Contact Us' => const ContactUsScreen(),
      'Policies' || 'Rules & Policy' => const PoliciesScreen(),
      'Services' => const ServicesScreen(),
      'Privacy Policy' => const PrivacyPolicyScreen(),
      _ => PlaceholderScreen(title: title),
    };

    return ResortContentHost(child: screen);
  }
}
