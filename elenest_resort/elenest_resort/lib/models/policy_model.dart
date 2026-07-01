import 'package:flutter/material.dart';

/// Resort policy / house rules card data.
class PolicyModel {
  const PolicyModel({
    required this.icon,
    required this.title,
    required this.description,
  });

  final IconData icon;
  final String title;
  final String description;
}

const defaultPolicies = [
  PolicyModel(
    icon: Icons.restaurant,
    title: 'Outside Food Policy',
    description:
        'Outside food and beverages may be limited in certain venues or packages—ask '
        'reservations when booking events or catered stays.',
  ),
  PolicyModel(
    icon: Icons.pool,
    title: 'Pool Safety Rules',
    description:
        'Swimming pool hours: 8:00 AM to 10:00 PM only. Children under 12 must have '
        'an adult present at the pool deck.',
  ),
  PolicyModel(
    icon: Icons.key,
    title: 'Check-in & Check-out',
    description:
        'Present a valid government ID at reception. Late checkout may be arranged '
        'subject to availability and a modest fee.',
  ),
  PolicyModel(
    icon: Icons.volume_off,
    title: 'Cleanliness & Conduct',
    description:
        'Quiet hours: typically 10:00 PM–7:00 AM. Keep music and gatherings at considerate levels.',
  ),
];
