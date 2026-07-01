import '../models/facility_model.dart';
import '../models/policy_model.dart';
import '../utils/constants.dart';
import 'api_service.dart';

/// Aggregated resort content for customer-facing screens — sourced from Supabase CMS.
class ResortContentData {
  const ResortContentData({
    required this.profile,
    required this.facilityCategories,
    required this.allFacilities,
    required this.policies,
    required this.faqs,
    required this.activities,
    required this.stories,
    required this.credentials,
  });

  final Map<String, dynamic> profile;
  final List<Map<String, dynamic>> facilityCategories;
  final List<Map<String, dynamic>> allFacilities;
  final List<Map<String, dynamic>> policies;
  final List<Map<String, dynamic>> faqs;
  final List<Map<String, dynamic>> activities;
  final List<Map<String, dynamic>> stories;
  final List<Map<String, dynamic>> credentials;

  String get resortName => profile['name'] as String? ?? AppStrings.appName;
  String get location => profile['location'] as String? ?? AppStrings.location;
  String get description =>
      profile['description'] as String? ?? AppStrings.aboutDescription;
  String get phone => profile['phone'] as String? ?? AppStrings.phone;
  String get email => profile['email'] as String? ?? AppStrings.email;
  String? get profileImage => profile['image'] as String?;

  List<Map<String, dynamic>> get upcomingEvents => activities
      .where((a) => (a['category'] as String? ?? '').toLowerCase() != 'past')
      .toList();

  List<Map<String, dynamic>> get pastEvents => activities
      .where((a) => (a['category'] as String? ?? '').toLowerCase() == 'past')
      .toList();
}

/// Loads and maps CMS tables into customer display models.
class ResortContentService {
  ResortContentService._();

  static final ResortContentService instance = ResortContentService._();

  Future<ResortContentData> load() async {
    final api = ApiService.instance;

    final profile = await api.getResortInfo();
    final rooms = await api.getRooms();
    final cards = await api.getContentCards();

    final policies = cards.where((c) => c['section'] == 'policies').toList()
      ..sort((a, b) =>
          ((a['sort_order'] as int?) ?? 0).compareTo((b['sort_order'] as int?) ?? 0));

    final faqs = cards.where((c) => c['section'] == 'faqs').toList()
      ..sort((a, b) =>
          ((a['sort_order'] as int?) ?? 0).compareTo((b['sort_order'] as int?) ?? 0));

    final activities = cards.where((c) => c['section'] == 'activities').toList();

    final stories = cards
        .where((c) => c['section'] == 'about' && c['type'] == 'story')
        .toList()
      ..sort((a, b) =>
          ((a['sort_order'] as int?) ?? 0).compareTo((b['sort_order'] as int?) ?? 0));

    final credentials = cards
        .where((c) => c['section'] == 'about' && c['type'] == 'credential')
        .toList()
      ..sort((a, b) =>
          ((a['sort_order'] as int?) ?? 0).compareTo((b['sort_order'] as int?) ?? 0));

    return ResortContentData(
      profile: profile,
      facilityCategories: _buildFacilityCategories(rooms),
      allFacilities: rooms,
      policies: policies.isEmpty ? _defaultPolicyCards() : policies,
      faqs: faqs.isEmpty ? _defaultFaqCards() : faqs,
      activities: activities.isEmpty ? _defaultActivityCards() : activities,
      stories: stories,
      credentials: credentials,
    );
  }

  static List<Map<String, dynamic>> _buildFacilityCategories(
    List<Map<String, dynamic>> rooms,
  ) {
    if (rooms.isEmpty) {
      return FacilityModel.defaultCatalog.map(_facilityModelToMap).toList();
    }

    final groups = <String, List<Map<String, dynamic>>>{};
    for (final room in rooms) {
      final category = room['category'] as String? ?? 'rooms';
      groups.putIfAbsent(category, () => []).add(room);
    }

    final order = ['rooms', 'cottages', 'halls'];
    final result = <Map<String, dynamic>>[];

    for (final category in order) {
      final items = groups[category];
      if (items == null || items.isEmpty) continue;

      num minPrice = items.first['price'] as num? ?? 0;
      for (final item in items) {
        final price = item['price'] as num? ?? 0;
        if (price < minPrice) minPrice = price;
      }

      final first = items.first;
      final defaults = _defaultForCategory(category);

      result.add({
        'category': category,
        'name': _categoryLabel(category),
        'description': first['description'] ?? defaults['description'],
        'price': minPrice,
        'price_unit': first['price_unit'] ?? defaults['price_unit'],
        'image': first['image'] ?? '',
        'facility_type': first['facility_type'] ?? defaults['facility_type'],
        'count': items.length,
      });
    }

    return result.isEmpty
        ? FacilityModel.defaultCatalog.map(_facilityModelToMap).toList()
        : result;
  }

  static Map<String, dynamic> _facilityModelToMap(FacilityModel f) {
    return {
      'category': switch (f.type) {
        FacilityType.room => 'rooms',
        FacilityType.cottage => 'cottages',
        FacilityType.hall => 'halls',
      },
      'name': f.displayTitle,
      'description': f.description,
      'price': f.price,
      'price_unit': switch (f.priceUnit) {
        PriceUnit.day => 'day',
        PriceUnit.event => 'event',
        PriceUnit.night => 'night',
      },
      'image': '',
      'facility_type': f.displayTitle,
      'count': 1,
    };
  }

  static String _categoryLabel(String category) => switch (category) {
        'cottages' => 'Cottages',
        'halls' => 'Event Hall',
        _ => 'Rooms',
      };

  static Map<String, String> _defaultForCategory(String category) =>
      switch (category) {
        'cottages' => {
            'description':
                'Shaded open-air cottages near the pool area for day tours and gatherings.',
            'price_unit': 'day',
            'facility_type': 'Cottage',
          },
        'halls' => {
            'description':
                'Host celebrations and special occasions in our spacious event halls.',
            'price_unit': 'event',
            'facility_type': 'Event Hall',
          },
        _ => {
            'description':
                'Comfortable rooms with cozy beds and private bathrooms for restful stays.',
            'price_unit': 'night',
            'facility_type': 'Room',
          },
      };

  static List<Map<String, dynamic>> _defaultPolicyCards() {
    return defaultPolicies
        .map(
          (p) => {
            'section': 'policies',
            'type': 'policy',
            'title': p.title,
            'body': p.description,
            'image_path': '',
          },
        )
        .toList();
  }

  static List<Map<String, dynamic>> _defaultFaqCards() {
    return const [
      (
        'What are check-in and check-out times?',
        'Check-in from 2:00 PM. Check-out by 12:00 NN unless late checkout is arranged.',
      ),
      (
        'Can we bring outside food?',
        'Outside food may be limited for certain packages — contact reservations when booking.',
      ),
      (
        'Is the pool open for day tours?',
        'Yes. Pool hours are 8:00 AM to 10:00 PM daily for guests and day-use visitors.',
      ),
      (
        'How do I book an event hall?',
        'Use Book Now or Contact Us with your event date, headcount, and setup needs.',
      ),
      (
        'Do you accept walk-ins?',
        'Walk-ins are welcome subject to availability. Booking ahead is recommended on weekends.',
      ),
    ].map(
      (f) => {
        'section': 'faqs',
        'type': 'faq',
        'title': f.$1,
        'body': f.$2,
      },
    ).toList();
  }

  static List<Map<String, dynamic>> _defaultActivityCards() {
    return const [
      ('Swimming', 'Enjoy the resort pool with family and friends from 8 AM to 10 PM.'),
      ('Events & Parties', 'Birthdays, reunions, and corporate gatherings in our event hall.'),
      ('Photo Spots', 'Scenic gardens, pool deck, and sunset views perfect for memories.'),
      ('Group Dining', 'Shared meals and barkada setups available with advance notice.'),
      ('Nature Walks', 'Explore Mataasnakahoy surroundings and fresh mountain air.'),
      ('Weekend Stays', 'Overnight rooms for couples, families, and solo travelers.'),
    ].map(
      (a) => {
        'section': 'activities',
        'type': 'activity',
        'title': a.$1,
        'body': a.$2,
        'category': 'promo',
      },
    ).toList();
  }
}
