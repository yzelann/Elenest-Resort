import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../core/utils/responsive.dart';
import '../services/api_service.dart';
import '../services/supabase_service.dart';

/// Feedback tab — reads and writes `public.guest_feedback` in Supabase.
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
  String? _loadError;
  String? _imageFileName;
  Uint8List? _imageBytes;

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
    setState(() {
      _loading = true;
      _loadError = null;
    });

    if (!SupabaseService.isReady) {
      if (mounted) {
        setState(() {
          _reviews = [];
          _loading = false;
          _loadError = 'Could not connect to Supabase.';
        });
      }
      return;
    }

    try {
      final reviews = await ApiService.instance.getGuestFeedback();
      if (mounted) {
        setState(() {
          _reviews = reviews;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _reviews = [];
          _loading = false;
          _loadError = error.toString().replaceAll('Exception: ', '');
        });
      }
    }
  }

  Future<void> _pickImage() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['jpg', 'jpeg', 'png', 'webp'],
      allowMultiple: false,
      withData: true,
    );

    if (!mounted || result == null || result.files.isEmpty) return;

    final file = result.files.single;
    final bytes = file.bytes;
    if (bytes == null || bytes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not read the selected image. Try again.')),
      );
      return;
    }

    setState(() {
      _imageFileName = file.name;
      _imageBytes = bytes;
    });
  }

  void _clearImage() {
    setState(() {
      _imageFileName = null;
      _imageBytes = null;
    });
  }

  Future<void> _submitReview() async {
    if (!ApiService.instance.isLoggedIn) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sign in to submit feedback to Elenest Resort.')),
      );
      return;
    }

    final comment = _commentController.text.trim();
    if (comment.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please write a comment')),
      );
      return;
    }

    setState(() => _submitting = true);
    try {
      await ApiService.instance.submitGuestFeedback(
        rating: _rating,
        comment: comment,
        imageBytes: _imageBytes,
        imageFileName: _imageFileName,
      );
      _commentController.clear();
      _rating = 5;
      _clearImage();
      await _loadReviews();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Thank you! Your feedback was saved.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString().replaceAll('Exception: ', ''))),
        );
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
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
          if (_loadError != null)
            Card(
              color: Colors.orange.shade50,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(
                  'Could not load guest feedback: $_loadError',
                  style: TextStyle(color: Colors.orange.shade900, fontSize: 13),
                ),
              ),
            ),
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
          if (_reviews.isEmpty)
            const Card(
              child: Padding(
                padding: EdgeInsets.all(16),
                child: Text('No guest feedback yet. Be the first to share your experience.'),
              ),
            )
          else
            ..._reviews.map((review) {
              final name = review['user_name'] as String? ?? 'Guest';
              final imageUrl = review['image_url'] as String?;
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: const Color(0xFFE8F5E9),
                            child: Text(
                              name.isNotEmpty ? name[0].toUpperCase() : 'G',
                              style: const TextStyle(
                                color: _pink,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  name,
                                  style: const TextStyle(fontWeight: FontWeight.bold),
                                ),
                                Row(
                                  children: List.generate(
                                    5,
                                    (i) => Icon(
                                      i < (review['rating'] as num).round()
                                          ? Icons.star
                                          : Icons.star_border,
                                      size: 14,
                                      color: Colors.amber,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(review['comment'] as String? ?? ''),
                      if (imageUrl != null && imageUrl.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8),
                          child: Image.network(
                            imageUrl,
                            height: 120,
                            width: double.infinity,
                            fit: BoxFit.cover,
                            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),
          const SizedBox(height: 8),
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
                  if (!ApiService.instance.isLoggedIn)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        'Sign in to save your feedback to Supabase.',
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                    ),
                  const SizedBox(height: 12),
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
                      labelText: 'Comment *',
                      hintText: 'Share your experience at Elenest Resort...',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      OutlinedButton.icon(
                        onPressed: _pickImage,
                        icon: const Icon(Icons.photo_camera_outlined),
                        label: Text(_imageFileName == null ? 'Add photo' : 'Change photo'),
                      ),
                      if (_imageBytes != null) ...[
                        const SizedBox(width: 8),
                        TextButton(onPressed: _clearImage, child: const Text('Remove')),
                      ],
                    ],
                  ),
                  if (_imageBytes != null) ...[
                    const SizedBox(height: 10),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.memory(
                        _imageBytes!,
                        height: 100,
                        width: double.infinity,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ],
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
