import 'dart:async';

import 'package:flutter/material.dart';

import '../models/review_model.dart';
import '../services/api_service.dart';
import '../services/supabase_service.dart';
import '../utils/constants.dart';

/// Guest reviews carousel loaded from `public.guest_feedback`.
class ReviewsSection extends StatefulWidget {
  const ReviewsSection({super.key});

  @override
  State<ReviewsSection> createState() => _ReviewsSectionState();
}

class _ReviewsSectionState extends State<ReviewsSection> {
  final _controller = PageController();
  int _index = 0;
  Timer? _timer;
  List<ReviewModel> _reviews = defaultReviews;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadReviews();
  }

  Future<void> _loadReviews() async {
    if (!SupabaseService.isReady) {
      if (mounted) setState(() => _loading = false);
      return;
    }

    try {
      final rows = await ApiService.instance.getGuestFeedback();
      if (!mounted) return;
      if (rows.isNotEmpty) {
        setState(() {
          _reviews = rows
              .map(
                (row) => ReviewModel(
                  name: row['user_name'] as String? ?? 'Guest',
                  comment: row['comment'] as String? ?? '',
                  stars: (row['rating'] as num?)?.round().clamp(1, 5) ?? 5,
                ),
              )
              .toList();
          _loading = false;
        });
        _restartAutoScroll();
      } else {
        setState(() => _loading = false);
      }
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _restartAutoScroll() {
    _timer?.cancel();
    if (_reviews.length <= 1) return;
    _timer = Timer.periodic(const Duration(seconds: 6), (_) {
      if (!mounted || !_controller.hasClients || _reviews.isEmpty) return;
      final next = (_index + 1) % _reviews.length;
      _controller.animateToPage(
        next,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOut,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return Container(
        color: AppColors.dark,
        padding: const EdgeInsets.symmetric(vertical: 48),
        child: const Center(
          child: CircularProgressIndicator(color: AppColors.pink),
        ),
      );
    }

    return Container(
      color: AppColors.dark,
      padding: const EdgeInsets.symmetric(vertical: 32),
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 16),
            child: Text(
              'Guest Reviews',
              style: TextStyle(
                color: Colors.white,
                fontSize: 22,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 260,
            child: PageView.builder(
              controller: _controller,
              itemCount: _reviews.length,
              onPageChanged: (i) => setState(() => _index = i),
              itemBuilder: (context, i) {
                final review = _reviews[i];
                return Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Card(
                    color: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Align(
                            alignment: Alignment.topRight,
                            child: Icon(
                              Icons.format_quote,
                              color: AppColors.pink,
                              size: 32,
                            ),
                          ),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: List.generate(5, (star) {
                              return Icon(
                                star < review.stars
                                    ? Icons.star
                                    : Icons.star_border,
                                color: Colors.amber,
                                size: 20,
                              );
                            }),
                          ),
                          const SizedBox(height: 16),
                          Expanded(
                            child: SingleChildScrollView(
                              child: Text(
                                review.comment,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  height: 1.5,
                                  fontSize: 14,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            review.name,
                            style: const TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 16,
                              color: AppColors.pink,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          const SizedBox(height: 16),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(
              _reviews.length,
              (i) => Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                width: _index == i ? 20 : 8,
                height: 8,
                decoration: BoxDecoration(
                  color: _index == i ? AppColors.pink : Colors.white38,
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
