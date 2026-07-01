import 'package:flutter/material.dart';

import '../widgets/resort_image.dart';

/// Resolves CMS image paths (full URL or empty) with bundled/network fallbacks.
class ContentImage extends StatelessWidget {
  const ContentImage({
    super.key,
    required this.imagePath,
    required this.fallbackAsset,
    required this.fallbackNetwork,
    this.fit = BoxFit.cover,
    this.height,
    this.width,
    this.borderRadius,
  });

  final String? imagePath;
  final String fallbackAsset;
  final String fallbackNetwork;
  final BoxFit fit;
  final double? height;
  final double? width;
  final BorderRadius? borderRadius;

  static bool isRemoteUrl(String? path) {
    if (path == null || path.isEmpty) return false;
    return path.startsWith('http://') || path.startsWith('https://');
  }

  @override
  Widget build(BuildContext context) {
    final path = imagePath?.trim() ?? '';
    Widget image;

    if (isRemoteUrl(path)) {
      image = Image.network(
        path,
        fit: fit,
        loadingBuilder: (context, child, progress) {
          if (progress == null) return child;
          return const Center(
            child: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          );
        },
        errorBuilder: (_, __, ___) => ResortImage(
          assetPath: fallbackAsset,
          networkUrl: fallbackNetwork,
          fit: fit,
        ),
      );
    } else {
      image = ResortImage(
        assetPath: fallbackAsset,
        networkUrl: fallbackNetwork,
        fit: fit,
      );
    }

    if (height != null || width != null) {
      image = SizedBox(height: height, width: width, child: image);
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return image;
  }
}

IconData policyIconFor(Map<String, dynamic> policy) {
  final kind = (policy['policy_type'] as String? ?? '').toLowerCase();
  final title = (policy['title'] as String? ?? '').toLowerCase();

  if (kind.contains('pool') || title.contains('pool')) return Icons.pool;
  if (title.contains('food') || title.contains('outside')) return Icons.restaurant;
  if (title.contains('check') || title.contains('key')) return Icons.key;
  if (title.contains('quiet') || title.contains('conduct')) return Icons.volume_off;
  if (title.contains('cancel')) return Icons.event_busy;
  return Icons.policy;
}

IconData activityIconFor(Map<String, dynamic> activity) {
  final title = (activity['title'] as String? ?? '').toLowerCase();
  final type = (activity['event_type'] as String? ?? '').toLowerCase();

  if (title.contains('pool') || title.contains('swim')) return Icons.pool;
  if (title.contains('event') || title.contains('part') || type.contains('event')) {
    return Icons.celebration;
  }
  if (title.contains('photo')) return Icons.photo_camera;
  if (title.contains('dining') || title.contains('food')) return Icons.restaurant;
  if (title.contains('nature') || title.contains('walk')) return Icons.hiking;
  if (title.contains('stay') || title.contains('room')) return Icons.nightlight;
  return Icons.local_activity;
}

String facilityUnitLabel(Map<String, dynamic> facility) {
  final unit = facility['price_unit'] as String? ?? 'night';
  return switch (unit) {
    'day' => 'Per Day',
    'event' => 'Per Event',
    _ => 'Per Night',
  };
}

num facilityPriceAmount(Map<String, dynamic> facility) {
  final price = facility['price'];
  if (price is num) return price;
  return num.tryParse('$price') ?? 0;
}
