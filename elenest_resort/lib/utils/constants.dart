import 'package:flutter/material.dart';

/// Brand colors, copy, and static homepage data for Elenest Resort.
class AppColors {
  static const pink = Color(0xFFD84373);
  static const green = Color(0xFF2E7D32);
  static const dark = Color(0xFF22222B);
  static const surface = Color(0xFFFFF8F6);
  static const cardBg = Colors.white;
}

class AppStrings {
  static const appName = 'Elenest Resort';
  static const location = 'Mataasnakahoy, Batangas';
  static const phone = '(043) 461 3457';
  static const email = 'info@elenestresort.com';

  static const aboutDescription =
      'Leave behind the pressures of daily life and step into a destination where '
      'comfort and nature come together. At Elenest Resort, we provide a calm atmosphere, '
      'modern facilities, and genuine hospitality to make every stay relaxing and unforgettable. '
      'Whether you\'re visiting for rest, quality time with loved ones, or a special occasion, '
      'Elenest is the perfect place to be.';

  static const facilitiesIntro =
      'From comfortable rooms to cozy cottages and a spacious event hall, Elenest Resort '
      'offers flexible spaces for overnight stays, family outings, and memorable celebrations. '
      'We currently offer 10 rooms (2 big, 8 small), 10 cottages, and 4 event halls.';
}

/// Asset paths — drop website images into assets/images/ to replace placeholders.
class AppAssets {
  /// Set to true after adding real PNG/JPG files under assets/images/.
  static const hasBundledImages = false;

  static const logo = 'assets/images/elenest_logo_pink.png';
  static const hero1 = 'assets/images/hero_1.png';
  static const hero2 = 'assets/images/hero_2.png';
  static const hero3 = 'assets/images/hero_3.png';
  static const about = 'assets/images/about.png';
  static const room1 = 'assets/images/room_1.png';
  static const policy = 'assets/images/policy.jpg';

  static const gallery = [
    'assets/images/gallery_1.png',
    'assets/images/gallery_2.png',
    'assets/images/gallery_3.png',
    'assets/images/gallery_4.png',
    'assets/images/gallery_5.png',
    'assets/images/gallery_6.png',
  ];
}

/// Network fallbacks when local assets are not yet bundled.
class AppNetworkImages {
  static const logo =
      'https://images.unsplash.com/photo-1566073771259-6a8506099945?w=200&q=80';
  static const hero1 =
      'https://images.unsplash.com/photo-1571896349842-33c89424de2d?w=800&q=80';
  static const hero2 =
      'https://images.unsplash.com/photo-1520250497591-112f2f40a3f4?w=800&q=80';
  static const hero3 =
      'https://images.unsplash.com/photo-1582719478250-c89cae4dc85b?w=800&q=80';
  static const about =
      'https://images.unsplash.com/photo-1566073771259-6a8506099945?w=800&q=80';
  static const room =
      'https://images.unsplash.com/photo-1631049307264-da0ec9d70304?w=800&q=80';
  static const cottage =
      'https://images.unsplash.com/photo-1449824913935-59a10b8d2000?w=800&q=80';
  static const hall =
      'https://images.unsplash.com/photo-1519167758481-83f29da79873?w=800&q=80';
  static const policy =
      'https://images.unsplash.com/photo-1551884170-09fb70a3a2ed?w=800&q=80';

  static const gallery = [
    'https://images.unsplash.com/photo-1571003123894-1f0594d2b5d9?w=600&q=80',
    'https://images.unsplash.com/photo-1564501049412-61c2a3083791?w=600&q=80',
    'https://images.unsplash.com/photo-1540541338287-41700207dee6?w=600&q=80',
    'https://images.unsplash.com/photo-1584132967334-10e028bd69f7?w=600&q=80',
    'https://images.unsplash.com/photo-1578683010236-f716ec9b6643?w=600&q=80',
    'https://images.unsplash.com/photo-1611892440500-45a792e5628b?w=600&q=80',
  ];
}

class HeroSlideData {
  const HeroSlideData({
    required this.assetPath,
    required this.networkUrl,
    required this.title,
    required this.subtitle,
    this.kicker,
    this.brandTitle = false,
  });

  final String assetPath;
  final String networkUrl;
  final String title;
  final String subtitle;
  final String? kicker;
  final bool brandTitle;
}

const heroSlides = [
  HeroSlideData(
    assetPath: AppAssets.hero1,
    networkUrl: AppNetworkImages.hero1,
    kicker: AppStrings.location,
    title: 'Elenest Resort',
    subtitle: 'Where happiness checks in and stress checks out.',
    brandTitle: true,
  ),
  HeroSlideData(
    assetPath: AppAssets.hero2,
    networkUrl: AppNetworkImages.hero2,
    title: 'Escape to Serenity',
    subtitle: 'Unwind, recharge, and enjoy a peaceful stay surrounded by nature.',
  ),
  HeroSlideData(
    assetPath: AppAssets.hero3,
    networkUrl: AppNetworkImages.hero3,
    title: 'Your Perfect Getaway',
    subtitle: 'Experience comfort, luxury, and tranquility all in one place.',
  ),
];

class StatItem {
  const StatItem({required this.value, required this.label});

  final String value;
  final String label;
}

const resortStats = [
  StatItem(value: '2500', label: 'Customer'),
  StatItem(value: '1250', label: 'Satisfied Customer'),
  StatItem(value: '150', label: 'Professional Staff'),
  StatItem(value: '3550', label: 'Rooms Maintained'),
];

/// Drawer navigation labels.
const drawerItems = [
  'Home',
  'About Us',
  'Reviews',
  'Facilities',
  "FAQ's",
  'Activities',
  'Contact Us',
  'Book Now',
];

String formatPhp(num value) => '₱${value.round()}';
