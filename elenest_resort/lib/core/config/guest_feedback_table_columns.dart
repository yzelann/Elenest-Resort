/// Maps app review/feedback fields to the website `public.guest_feedback` table.
library;

import 'dart:math';

class GuestFeedbackTableColumns {
  GuestFeedbackTableColumns._();

  static final _random = Random.secure();
  static const _idAlphabet = 'abcdefghijklmnopqrstuvwxyz0123456789';

  static const table = 'guest_feedback';
  static const id = 'id';
  static const userId = 'user_id';
  static const guestName = 'guest_name';
  static const guestEmail = 'guest_email';
  static const bookingId = 'booking_id';
  static const stars = 'stars';
  static const comment = 'comment';
  static const photoUrl = 'photo_url';
  static const createdAt = 'created_at';

  /// App-only labels (not stored unless a `source` column is added later).
  static const sourceReview = 'review';
  static const sourceLogout = 'logout';

  /// Website uses short text ids (e.g. `mqvl2kyc7vfgir`), not UUID defaults.
  static String newFeedbackId() {
    return List.generate(
      14,
      (_) => _idAlphabet[_random.nextInt(_idAlphabet.length)],
    ).join();
  }

  /// Matches the live website/Supabase row shape (no `source` column).
  static Map<String, dynamic> toInsertPayload({
    required String? userId,
    required String userName,
    required String? userEmail,
    required double rating,
    required String comment,
    String? photoUrl,
  }) {
    final payload = <String, dynamic>{
      GuestFeedbackTableColumns.id: newFeedbackId(),
      GuestFeedbackTableColumns.guestName: userName,
      GuestFeedbackTableColumns.guestEmail: userEmail ?? '',
      GuestFeedbackTableColumns.stars: rating.round().clamp(1, 5),
      GuestFeedbackTableColumns.comment: comment,
      GuestFeedbackTableColumns.photoUrl: photoUrl ?? '',
    };
    if (userId != null) payload[GuestFeedbackTableColumns.userId] = userId;
    return payload;
  }

  static Map<String, dynamic> toAppReviewMap(Map<String, dynamic> row) {
    return {
      'id': row[id]?.toString(),
      'user_name': row[guestName] ?? 'Guest',
      'rating': (row[stars] as num?)?.toDouble() ?? 5,
      'comment': row[comment] ?? '',
      'created_at': row[createdAt]?.toString(),
      'image_url': _readPhoto(row),
      'source': sourceReview,
    };
  }

  static String? _readPhoto(Map<String, dynamic> row) {
    final value = row[photoUrl]?.toString();
    if (value == null || value.isEmpty) return null;
    return value;
  }
}
