import 'dart:async';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../core/config/bookings_table_columns.dart';
import 'api_service.dart';
import 'supabase_service.dart';

/// Broadcasts reservation and availability changes so every role stays in sync.
class RealtimeSyncService {
  RealtimeSyncService._();

  static final RealtimeSyncService instance = RealtimeSyncService._();

  final StreamController<void> _reservationsController =
      StreamController<void>.broadcast();
  final StreamController<void> _blockedDatesController =
      StreamController<void>.broadcast();
  final StreamController<void> _roomCatalogController =
      StreamController<void>.broadcast();
  final StreamController<void> _contentController =
      StreamController<void>.broadcast();

  RealtimeChannel? _reservationsChannel;
  RealtimeChannel? _blockedDatesChannel;
  RealtimeChannel? _roomCatalogChannel;
  RealtimeChannel? _notificationsChannel;
  bool _supabaseStarted = false;
  bool _holdTimerStarted = false;

  final StreamController<void> _notificationsController =
      StreamController<void>.broadcast();

  /// Fires when any reservation is created, updated, or deleted.
  Stream<void> get reservationsChanged => _reservationsController.stream;

  /// Fires when manager blocks or unblocks a date.
  Stream<void> get blockedDatesChanged => _blockedDatesController.stream;

  /// Fires when a facility is added, updated, or removed in room_catalog.
  Stream<void> get roomCatalogChanged => _roomCatalogController.stream;

  /// Fires when CMS content (about, FAQs, activities, policies) changes.
  Stream<void> get contentChanged => _contentController.stream;

  /// Fires when a customer notification is created or read.
  Stream<void> get notificationsChanged => _notificationsController.stream;

  void notifyNotificationsChanged() {
    if (!_notificationsController.isClosed) {
      _notificationsController.add(null);
    }
  }

  /// Combined stream for calendar / availability views.
  Stream<void> get availabilityChanged => StreamGroup.merge<void>([
        reservationsChanged,
        blockedDatesChanged,
        roomCatalogChanged,
      ]);

  void notifyReservationsChanged() {
    if (!_reservationsController.isClosed) {
      _reservationsController.add(null);
    }
  }

  void notifyBlockedDatesChanged() {
    if (!_blockedDatesController.isClosed) {
      _blockedDatesController.add(null);
    }
  }

  void notifyRoomCatalogChanged() {
    if (!_roomCatalogController.isClosed) {
      _roomCatalogController.add(null);
    }
  }

  void notifyContentChanged() {
    if (!_contentController.isClosed) {
      _contentController.add(null);
    }
  }

  /// Subscribe to reservation changes. Returns a subscription to cancel in [dispose].
  StreamSubscription<void> subscribeReservations(void Function() onChanged) {
    _ensureSupabaseChannels();
    _ensureHoldExpiryTimer();
    return reservationsChanged.listen((_) => onChanged());
  }

  /// Subscribe to customer notification changes.
  StreamSubscription<void> subscribeNotifications(void Function() onChanged) {
    _ensureSupabaseChannels();
    return notificationsChanged.listen((_) => onChanged());
  }

  /// Subscribe to reservation + blocked-date + facility catalog changes for calendars.
  StreamSubscription<void> subscribeAvailability(void Function() onChanged) {
    _ensureSupabaseChannels();
    _ensureHoldExpiryTimer();
    return availabilityChanged.listen((_) => onChanged());
  }

  /// Subscribe to room_catalog changes (facilities management).
  StreamSubscription<void> subscribeRoomCatalog(void Function() onChanged) {
    _ensureSupabaseChannels();
    return roomCatalogChanged.listen((_) => onChanged());
  }

  /// Subscribe to CMS content changes (about, FAQs, activities, policies).
  StreamSubscription<void> subscribeContent(void Function() onChanged) {
    _ensureSupabaseChannels();
    return contentChanged.listen((_) => onChanged());
  }

  void _ensureSupabaseChannels() {
    if (_supabaseStarted || !SupabaseService.isReady) return;
    _supabaseStarted = true;

    final client = SupabaseService.instance.client;

    _reservationsChannel = client
        .channel('elenest-bookings')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: BookingsTableColumns.table,
          callback: (_) => notifyReservationsChanged(),
        )
        .subscribe();

    _blockedDatesChannel = client
        .channel('elenest-blocked-dates')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'manager_blocked_dates',
          callback: (_) => notifyBlockedDatesChanged(),
        )
        .subscribe();

    _roomCatalogChannel = client
        .channel('elenest-room-catalog')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'room_catalog',
          callback: (_) => notifyRoomCatalogChanged(),
        )
        .subscribe();

    void listenContentTable(String table) {
      client
          .channel('elenest-content-$table')
          .onPostgresChanges(
            event: PostgresChangeEvent.all,
            schema: 'public',
            table: table,
            callback: (_) => notifyContentChanged(),
          )
          .subscribe();
    }

    listenContentTable('content_about');
    listenContentTable('content_faqs');
    listenContentTable('content_activities');
    listenContentTable('policies');

    _notificationsChannel = client
        .channel('elenest-notifications')
        .onPostgresChanges(
          event: PostgresChangeEvent.all,
          schema: 'public',
          table: 'customer_notifications',
          callback: (_) => notifyNotificationsChanged(),
        )
        .subscribe();

    _startHoldExpiryTimer();
  }

  void _ensureHoldExpiryTimer() {
    if (_holdTimerStarted) return;
    _holdTimerStarted = true;
    _startHoldExpiryTimer();
  }

  Timer? _holdExpiryTimer;

  void _startHoldExpiryTimer() {
    _holdExpiryTimer?.cancel();
    _holdExpiryTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
      await ApiService.instance.expireStalePaymentHolds();
    });
  }

  void dispose() {
    _holdExpiryTimer?.cancel();
    _reservationsChannel?.unsubscribe();
    _blockedDatesChannel?.unsubscribe();
    _roomCatalogChannel?.unsubscribe();
    _notificationsChannel?.unsubscribe();
    _reservationsController.close();
    _blockedDatesController.close();
    _roomCatalogController.close();
    _contentController.close();
    _notificationsController.close();
  }
}

/// Merges multiple streams — lightweight helper to avoid extra dependencies.
class StreamGroup {
  static Stream<T> merge<T>(Iterable<Stream<T>> streams) {
    final controller = StreamController<T>.broadcast();
    final subscriptions = <StreamSubscription<T>>[];

    for (final stream in streams) {
      subscriptions.add(stream.listen(controller.add));
    }

    controller.onCancel = () {
      for (final sub in subscriptions) {
        sub.cancel();
      }
    };

    return controller.stream;
  }
}
