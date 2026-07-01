/// Customer-facing notification types shown in the home/profile bell panel.
class CustomerNotificationType {
  CustomerNotificationType._();

  static const bookingConfirmed = 'booking_confirmed';
  static const bookingReminder = 'booking_reminder';
  static const bookingUpdated = 'booking_updated';
  static const specialOffer = 'special_offer';
  static const reviewRequest = 'review_request';

  static const all = {
    bookingConfirmed,
    bookingReminder,
    bookingUpdated,
    specialOffer,
    reviewRequest,
  };
}
