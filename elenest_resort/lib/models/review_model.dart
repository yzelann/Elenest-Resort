/// Guest review data (converted from website JavaScript / localStorage).
class ReviewModel {
  const ReviewModel({
    required this.name,
    required this.comment,
    required this.stars,
  });

  final String name;
  final String comment;
  final int stars;
}

const defaultReviews = [
  ReviewModel(
    name: 'Joan Briones',
    stars: 5,
    comment:
        'Our stay at Elenest Resort was truly unforgettable. The ambiance is peaceful, '
        'the staff are welcoming, and everything feels like a perfect escape from the city. '
        'Highly recommended!',
  ),
  ReviewModel(
    name: 'Mark Dela Cruz',
    stars: 4,
    comment:
        'Relaxing environment and attentive staff. Food was great too. We will definitely '
        'come back for another weekend getaway.',
  ),
  ReviewModel(
    name: 'Angela Santos',
    stars: 5,
    comment:
        'Excellent service and smooth check-in. Perfect for celebrations with family and friends.',
  ),
];
