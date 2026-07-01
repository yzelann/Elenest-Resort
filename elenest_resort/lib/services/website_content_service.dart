import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

/// Maps manager content UI ↔ website Supabase content tables.
class WebsiteContentService {
  WebsiteContentService(this.client);

  final SupabaseClient client;
  static const _uuid = Uuid();

  Future<List<Map<String, dynamic>>> fetchContentCards() async {
    final cards = <Map<String, dynamic>>[];

    try {
      final aboutRows = await client
          .from('content_about')
          .select()
          .inFilter('kind', ['story', 'credential'])
          .order('sort_order')
          .order('updated_at', ascending: false);
      for (final row in aboutRows as List) {
        final kind = row['kind'] as String? ?? 'story';
        cards.add({
          'id': row['id']?.toString(),
          'section': 'about',
          'type': kind == 'credential' ? 'credential' : 'story',
          'title': row['title'] ?? '',
          'body': row['body'] ?? '',
          'image_path': row['image'] ?? '',
          'sort_order': row['sort_order'] ?? 0,
        });
      }
    } catch (_) {}

    try {
      final faqRows =
          await client.from('content_faqs').select().order('sort_order');
      for (final row in faqRows as List) {
        cards.add({
          'id': row['id']?.toString(),
          'section': 'faqs',
          'type': 'faq',
          'title': row['question'] ?? '',
          'body': row['answer'] ?? '',
          'sort_order': row['sort_order'] ?? 0,
          'button_label': row['cta_label'] ?? '',
          'button_link': row['cta_href'] ?? '',
          'image_path': '',
        });
      }
    } catch (_) {}

    try {
      final actRows = await client
          .from('content_activities')
          .select()
          .order('updated_at', ascending: false);
      for (final row in actRows as List) {
        cards.add({
          'id': row['id']?.toString(),
          'section': 'activities',
          'type': 'activity',
          'category': row['category'] == 'past'
              ? 'Past event'
              : 'Promotion / upcoming event',
          'event_type': row['type'] ?? 'Event',
          'title': row['title'] ?? '',
          'date_label': row['date'] ?? '',
          'body': row['description'] ?? '',
          'badge_label': row['badge'] ?? '',
          'image_path': row['image'] ?? '',
          'image_alt': row['image_alt'] ?? '',
          'notify_guests': false,
        });
      }
    } catch (_) {}

    try {
      final policyRows =
          await client.from('policies').select().order('sort_order');
      for (final row in policyRows as List) {
        cards.add({
          'id': row['id']?.toString(),
          'section': 'policies',
          'type': 'policy',
          'policy_type':
              row['kind'] == 'pool' ? 'Pool policy' : 'General policy',
          'title': row['title'] ?? '',
          'body': row['description'] ?? '',
          'image_path': row['image'] ?? '',
        });
      }
    } catch (_) {}

    return cards;
  }

  Future<void> saveContentCard(
    Map<String, dynamic> card, {
    required bool isNew,
  }) async {
    final section = card['section'] as String? ?? '';
    switch (section) {
      case 'about':
        await _saveAboutCard(card, isNew: isNew);
      case 'faqs':
        await _saveFaq(card, isNew: isNew);
      case 'activities':
        await _saveActivity(card, isNew: isNew);
      case 'policies':
        await _savePolicy(card, isNew: isNew);
      case 'facilities':
        await _saveFacility(card, isNew: isNew);
      default:
        throw Exception('Unknown content section: $section');
    }
  }

  Future<bool> roomCatalogHasId(String id) async {
    if (id.isEmpty) return false;
    try {
      final row = await client
          .from('room_catalog')
          .select('id')
          .eq('id', id)
          .maybeSingle();
      return row != null;
    } catch (_) {
      return false;
    }
  }

  Future<void> deleteContentCard(String id, String section) async {
    switch (section) {
      case 'about':
        await _deleteAboutCard(id);
      case 'faqs':
        await client.from('content_faqs').delete().eq('id', id);
      case 'activities':
        await client.from('content_activities').delete().eq('id', id);
      case 'policies':
        await client.from('policies').delete().eq('id', id);
      case 'facilities':
        await client.from('room_catalog').delete().eq('id', id);
    }
  }

  Future<void> _saveAboutCard(Map<String, dynamic> card, {required bool isNew}) async {
    final cardType = card['type'] as String? ?? 'story';
    final kind = cardType == 'credential' ? 'credential' : 'story';

    final id = card['id']?.toString() ??
        (isNew ? 'about-$kind-${_uuid.v4()}' : null);
    if (id == null) throw Exception('About card id is required');
    if (id == 'profile') throw Exception('Cannot overwrite the resort profile row');

    var sortOrder = card['sort_order'] as int?;
    if (sortOrder == null) {
      if (isNew) {
        try {
          final rows = await client
              .from('content_about')
              .select('sort_order')
              .eq('kind', kind)
              .order('sort_order', ascending: false)
              .limit(1);
          final list = rows as List;
          sortOrder = list.isEmpty
              ? 1
              : ((list.first['sort_order'] as num?)?.toInt() ?? 0) + 1;
        } catch (_) {
          sortOrder = 1;
        }
      } else {
        try {
          final existing = await client
              .from('content_about')
              .select('sort_order')
              .eq('id', id)
              .maybeSingle();
          sortOrder = (existing?['sort_order'] as num?)?.toInt() ?? 0;
        } catch (_) {
          sortOrder = 0;
        }
      }
    }

    try {
      await client.from('content_about').upsert({
        'id': id,
        'kind': kind,
        'title': card['title'] ?? '',
        'body': card['body'] ?? '',
        'image': card['image_path'] ?? '',
        'sort_order': sortOrder,
        'updated_at': DateTime.now().toIso8601String(),
      });
    } on PostgrestException catch (error) {
      throw Exception('Could not save About Us card: ${error.message}');
    }
  }

  Future<void> _deleteAboutCard(String id) async {
    if (id == 'profile') return;
    await client.from('content_about').delete().eq('id', id);
  }

  Future<void> _saveFaq(Map<String, dynamic> card, {required bool isNew}) async {
    final id = card['id']?.toString() ?? (isNew ? 'faq-${_uuid.v4()}' : null);
    if (id == null) throw Exception('FAQ id is required');
    await client.from('content_faqs').upsert({
      'id': id,
      'question': card['title'] ?? '',
      'answer': card['body'] ?? '',
      'sort_order': card['sort_order'] ?? 0,
      'cta_label': card['button_label'] ?? '',
      'cta_href': card['button_link'] ?? '',
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> _saveActivity(Map<String, dynamic> card, {required bool isNew}) async {
    final id = card['id']?.toString() ?? (isNew ? 'act-${_uuid.v4()}' : null);
    if (id == null) throw Exception('Activity id is required');
    final categoryLabel = card['category'] as String? ?? '';
    await client.from('content_activities').upsert({
      'id': id,
      'type': card['event_type'] ?? 'Event',
      'title': card['title'] ?? '',
      'date': card['date_label'] ?? '',
      'description': card['body'] ?? '',
      'badge': card['badge_label'] ?? '',
      'category': categoryLabel.toLowerCase().contains('past') ? 'past' : 'promo',
      'image': card['image_path'] ?? '',
      'image_alt': card['image_alt'] ?? '',
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  Future<void> _savePolicy(Map<String, dynamic> card, {required bool isNew}) async {
    final id = card['id']?.toString() ?? (isNew ? 'pol-${_uuid.v4()}' : null);
    if (id == null) throw Exception('Policy id is required');
    final policyType = card['policy_type'] as String? ?? '';
    await client.from('policies').upsert({
      'id': id,
      'kind': policyType.toLowerCase().contains('pool') ? 'pool' : 'general',
      'title': card['title'] ?? '',
      'description': card['body'] ?? '',
      'image': card['image_path'] ?? '',
      'sort_order': card['sort_order'] ?? 0,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }

  /// Inserts default bookable units when the catalog is empty (first-time setup).
  Future<void> seedDefaultFacilitiesIfEmpty() async {
    try {
      final existing =
          await client.from('room_catalog').select('id').limit(1);
      if ((existing as List).isNotEmpty) return;

      for (final row in defaultRoomCatalogRows) {
        await client.from('room_catalog').upsert(row);
      }
    } catch (_) {}
  }

  /// Default rows for room_catalog — same units guests see when booking.
  static const defaultRoomCatalogRows = [
    {'id': 'small-room-1', 'type': 'room', 'room_kind': 'small', 'name': 'Small Room 1', 'description': 'Cozy room ideal for couples or solo guests.', 'price': 2500, 'price_unit': 'night', 'sort_order': 1, 'active': true},
    {'id': 'small-room-2', 'type': 'room', 'room_kind': 'small', 'name': 'Small Room 2', 'description': 'Cozy room ideal for couples or solo guests.', 'price': 2500, 'price_unit': 'night', 'sort_order': 2, 'active': true},
    {'id': 'small-room-3', 'type': 'room', 'room_kind': 'small', 'name': 'Small Room 3', 'description': 'Cozy room ideal for couples or solo guests.', 'price': 2500, 'price_unit': 'night', 'sort_order': 3, 'active': true},
    {'id': 'small-room-4', 'type': 'room', 'room_kind': 'small', 'name': 'Small Room 4', 'description': 'Cozy room ideal for couples or solo guests.', 'price': 2500, 'price_unit': 'night', 'sort_order': 4, 'active': true},
    {'id': 'small-room-5', 'type': 'room', 'room_kind': 'small', 'name': 'Small Room 5', 'description': 'Cozy room ideal for couples or solo guests.', 'price': 2500, 'price_unit': 'night', 'sort_order': 5, 'active': true},
    {'id': 'small-room-6', 'type': 'room', 'room_kind': 'small', 'name': 'Small Room 6', 'description': 'Cozy room ideal for couples or solo guests.', 'price': 2500, 'price_unit': 'night', 'sort_order': 6, 'active': true},
    {'id': 'small-room-7', 'type': 'room', 'room_kind': 'small', 'name': 'Small Room 7', 'description': 'Cozy room ideal for couples or solo guests.', 'price': 2500, 'price_unit': 'night', 'sort_order': 7, 'active': true},
    {'id': 'small-room-8', 'type': 'room', 'room_kind': 'small', 'name': 'Small Room 8', 'description': 'Cozy room ideal for couples or solo guests.', 'price': 2500, 'price_unit': 'night', 'sort_order': 8, 'active': true},
    {'id': 'big-room-1', 'type': 'room', 'room_kind': 'big', 'name': 'Big Room 1', 'description': 'Spacious room with lounge area for families.', 'price': 7500, 'price_unit': 'night', 'sort_order': 9, 'active': true},
    {'id': 'big-room-2', 'type': 'room', 'room_kind': 'big', 'name': 'Big Room 2', 'description': 'Spacious room with lounge area for families.', 'price': 7500, 'price_unit': 'night', 'sort_order': 10, 'active': true},
    {'id': 'cottage-1', 'type': 'cottage', 'name': 'Cottage 1', 'description': 'Shaded open-air cottage near the pool area.', 'price': 1000, 'price_unit': 'day', 'sort_order': 11, 'active': true},
    {'id': 'cottage-2', 'type': 'cottage', 'name': 'Cottage 2', 'description': 'Shaded open-air cottage near the pool area.', 'price': 1000, 'price_unit': 'day', 'sort_order': 12, 'active': true},
    {'id': 'cottage-3', 'type': 'cottage', 'name': 'Cottage 3', 'description': 'Shaded open-air cottage near the pool area.', 'price': 1000, 'price_unit': 'day', 'sort_order': 13, 'active': true},
    {'id': 'cottage-4', 'type': 'cottage', 'name': 'Cottage 4', 'description': 'Shaded open-air cottage near the pool area.', 'price': 1000, 'price_unit': 'day', 'sort_order': 14, 'active': true},
    {'id': 'cottage-5', 'type': 'cottage', 'name': 'Cottage 5', 'description': 'Shaded open-air cottage near the pool area.', 'price': 1000, 'price_unit': 'day', 'sort_order': 15, 'active': true},
    {'id': 'cottage-6', 'type': 'cottage', 'name': 'Cottage 6', 'description': 'Shaded open-air cottage near the pool area.', 'price': 1000, 'price_unit': 'day', 'sort_order': 16, 'active': true},
    {'id': 'cottage-7', 'type': 'cottage', 'name': 'Cottage 7', 'description': 'Shaded open-air cottage near the pool area.', 'price': 1000, 'price_unit': 'day', 'sort_order': 17, 'active': true},
    {'id': 'cottage-8', 'type': 'cottage', 'name': 'Cottage 8', 'description': 'Shaded open-air cottage near the pool area.', 'price': 1000, 'price_unit': 'day', 'sort_order': 18, 'active': true},
    {'id': 'cottage-9', 'type': 'cottage', 'name': 'Cottage 9', 'description': 'Shaded open-air cottage near the pool area.', 'price': 1000, 'price_unit': 'day', 'sort_order': 19, 'active': true},
    {'id': 'cottage-10', 'type': 'cottage', 'name': 'Cottage 10', 'description': 'Shaded open-air cottage near the pool area.', 'price': 1000, 'price_unit': 'day', 'sort_order': 20, 'active': true},
    {'id': 'event-hall-1', 'type': 'hall', 'name': 'Event Hall 1', 'description': 'Elegant hall for celebrations and gatherings.', 'price': 10000, 'price_unit': 'event', 'sort_order': 21, 'active': true},
    {'id': 'event-hall-2', 'type': 'hall', 'name': 'Event Hall 2', 'description': 'Elegant hall for celebrations and gatherings.', 'price': 10000, 'price_unit': 'event', 'sort_order': 22, 'active': true},
    {'id': 'event-hall-3', 'type': 'hall', 'name': 'Event Hall 3', 'description': 'Elegant hall for celebrations and gatherings.', 'price': 10000, 'price_unit': 'event', 'sort_order': 23, 'active': true},
    {'id': 'event-hall-4', 'type': 'hall', 'name': 'Event Hall 4', 'description': 'Elegant hall for celebrations and gatherings.', 'price': 10000, 'price_unit': 'event', 'sort_order': 24, 'active': true},
  ];

  Future<void> _saveFacility(Map<String, dynamic> card, {required bool isNew}) async {
    final id = card['id']?.toString() ?? (isNew ? 'fac-${_uuid.v4()}' : null);
    if (id == null) throw Exception('Facility id is required');
    final facilityType = card['facility_type'] as String? ?? 'Room';
    String type = 'room';
    if (facilityType.toLowerCase().contains('cottage')) type = 'cottage';
    if (facilityType.toLowerCase().contains('hall') ||
        facilityType.toLowerCase().contains('event')) {
      type = 'hall';
    }
    final rateType = card['rate_type'] as String? ?? '';
    String priceUnit = 'night';
    if (rateType.toLowerCase().contains('day')) priceUnit = 'day';
    if (rateType.toLowerCase().contains('event')) priceUnit = 'event';

    var sortOrder = card['sort_order'] as int?;
    if (!isNew && sortOrder == null) {
      try {
        final existing = await client
            .from('room_catalog')
            .select('sort_order')
            .eq('id', id)
            .maybeSingle();
        sortOrder = existing?['sort_order'] as int?;
      } catch (_) {}
    }
    if (sortOrder == null) {
      try {
        final rows = await client
            .from('room_catalog')
            .select('sort_order')
            .order('sort_order', ascending: false)
            .limit(1);
        final list = rows as List;
        sortOrder = list.isEmpty
            ? 1
            : ((list.first['sort_order'] as num?)?.toInt() ?? 0) + 1;
      } catch (_) {
        sortOrder = 1;
      }
    }

    String? roomKind;
    if (type == 'room') {
      final size = (card['room_size'] as String? ?? '').toLowerCase();
      if (size.contains('large') || size == 'big') {
        roomKind = 'big';
      } else if (size.contains('couple')) {
        roomKind = 'couple';
      } else if (size != 'select size') {
        roomKind = 'small';
      }
    }

    await client.from('room_catalog').upsert({
      'id': id,
      'type': type,
      if (roomKind != null) 'room_kind': roomKind,
      'name': card['title'] ?? '',
      'price': double.tryParse(card['price']?.toString() ?? '') ?? 0,
      'price_unit': priceUnit,
      'image': card['image_path'] ?? '',
      'description': card['body'] ?? '',
      'active': true,
      'sort_order': sortOrder,
      'updated_at': DateTime.now().toIso8601String(),
    });
  }
}
