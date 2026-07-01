import 'package:flutter/material.dart';

import '../widgets/booking/booking_wizard.dart';
import '../widgets/layout/responsive_content.dart';

/// Booking tab — multi-step reservation wizard with appointments panel.
class BookingScreen extends StatelessWidget {
  const BookingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: ResponsiveContent(
        padding: EdgeInsets.zero,
        child: const BookingWizard(),
      ),
    );
  }
}
