import 'package:flutter/material.dart';

import '../core/utils/responsive.dart';
import '../services/api_service.dart';

/// Feedback tab — view guest reviews and submit your own rating.
class FeedbackScreen extends StatefulWidget {
  const FeedbackScreen({super.key});

  @override
  State<FeedbackScreen> createState() => _FeedbackScreenState();
}

class _FeedbackScreenState extends State<FeedbackScreen> {
  static const _pink = Color(0xFFD84373);
  static const _green = Color(0xFF2E7D32);

  final _commentController = TextEditingController();
  List<Map<String, dynamic>> _reviews = [];
  double _rating = 5;
  bool _loading = true;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  Future<void> _loadReviews() async {
    final reviews = await ApiService.instance.getReviews();
    if (mounted) {
      setState(() {
        _reviews = reviews;
        _loading = false;
      });
    }
  }

  /// Validates comment and submits review via API.
  Future<void> _submitReview() async {
    if (_commentController.text.trim().length < 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please write at least 10 characters')),
      );
      return;
    }

    setState(() => _submitting = true);
    await ApiService.instance.submitReview(
      rating: _rating,
      comment: _commentController.text.trim(),
    );

    // Add locally for instant feedback in demo mode
    setState(() {
      _reviews.insert(0, {
        'user_name': ApiService.instance.currentUser?['fullName'] ?? 'You',
        'rating': _rating,
        'comment': _commentController.text.trim(),
      });
      _commentController.clear();
      _rating = 5;
      _submitting = false;
    });

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Thank you for your feedback!')),
      );
    }
  }

  double get _averageRating {
    if (_reviews.isEmpty) return 0;
    return _reviews
            .map((r) => (r['rating'] as num).toDouble())
            .reduce((a, b) => a + b) /
        _reviews.length;
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(child: CircularProgressIndicator(color: _pink));
    }

    return RefreshIndicator(
      onRefresh: _loadReviews,
      color: _pink,
      child: ListView(
        padding: EdgeInsets.fromLTRB(16, 16, 16, context.bottomNavPadding),
        children: [
          // Average rating summary card
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            color: const Color(0xFFE8F5E9),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Column(
                    children: [
                      Text(
                        _averageRating.toStringAsFixed(1),
                        style: const TextStyle(
                          fontSize: 36,
                          fontWeight: FontWeight.bold,
                          color: _green,
                        ),
                      ),
                      Row(
                        children: List.generate(
                          5,
                          (i) => Icon(
                            i < _averageRating.round()
                                ? Icons.star
                                : Icons.star_border,
                            color: Colors.amber,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(width: 20),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Guest Reviews',
                          style: Theme.of(context).textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: _green,
                              ),
                        ),
                        Text('${_reviews.length} reviews from happy guests'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          // Existing reviews list
          ..._reviews.map((review) => Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(16),
                  leading: CircleAvatar(
                    backgroundColor: const Color(0xFFE8F5E9),
                    child: Text(
                      (review['user_name'] as String)[0].toUpperCase(),
                      style: const TextStyle(color: _pink, fontWeight: FontWeight.bold),
                    ),
                  ),
                  title: Row(
                    children: [
                      Text(
                        review['user_name'] as String,
                        style: const TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const Spacer(),
                      ...List.generate(
                        5,
                        (i) => Icon(
                          i < (review['rating'] as num).round()
                              ? Icons.star
                              : Icons.star_border,
                          size: 14,
                          color: Colors.amber,
                        ),
                      ),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(review['comment'] as String),
                  ),
                  isThreeLine: true,
                ),
              )),
          const SizedBox(height: 8),
          // Write a review form
          Card(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Write a Review',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: _green,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                  const SizedBox(height: 12),
                  // Star rating picker
                  Row(
                    children: List.generate(
                      5,
                      (i) => IconButton(
                        icon: Icon(
                          i < _rating ? Icons.star : Icons.star_border,
                          color: Colors.amber,
                          size: 32,
                        ),
                        onPressed: () => setState(() => _rating = i + 1.0),
                      ),
                    ),
                  ),
                  TextField(
                    controller: _commentController,
                    maxLines: 4,
                    decoration: const InputDecoration(
                      hintText: 'Share your experience at Elenest Resort...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _submitting ? null : _submitReview,
                      style: FilledButton.styleFrom(
                        backgroundColor: _pink,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(28),
                        ),
                      ),
                      child: _submitting
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text('Submit Review'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
