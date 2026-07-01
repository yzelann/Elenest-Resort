import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../utils/content_image.dart';
import '../widgets/resort/resort_content_scope.dart';

/// Events and updates section — live from content_activities.
class UpdatesSection extends StatelessWidget {
  const UpdatesSection({super.key});

  @override
  Widget build(BuildContext context) {
    final content = ResortContentScope.dataOf(context);
    final events = content?.upcomingEvents ?? [];
    final highlights = events.length > 2 ? events.sublist(2) : <Map<String, dynamic>>[];
    final featured = events.take(2).toList();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'UPDATES',
            style: TextStyle(
              fontSize: 13,
              letterSpacing: 2,
              color: AppColors.green,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            'Latest from Elenest',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          const Text(
            'News, highlights, and stories from Elenest Resort in Mataasnakahoy, Batangas — your nature-inspired escape.',
            style: TextStyle(height: 1.5),
          ),
          const SizedBox(height: 16),
          if (events.isEmpty && (ResortContentScope.maybeOf(context)?.loading ?? false))
            const Center(child: CircularProgressIndicator())
          else ...[
            ...featured.map((event) => _NewsCard(event: event)),
            ...highlights.map((event) => _NewsHighlight(event: event)),
          ],
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({required this.event});

  final Map<String, dynamic> event;

  @override
  Widget build(BuildContext context) {
    final title = event['title'] as String? ?? '';
    final body = event['body'] as String? ?? '';
    final dateLabel = event['date_label'] as String? ?? '';
    final badge = event['badge_label'] as String? ?? '';
    final meta = [badge, dateLabel].where((s) => s.isNotEmpty).join(' · ');
    final imagePath = event['image_path'] as String? ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 160,
            width: double.infinity,
            child: ContentImage(
              imagePath: imagePath,
              fallbackAsset: AppAssets.hero2,
              fallbackNetwork: AppNetworkImages.hero2,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
                if (meta.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Text(
                    meta,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
                const SizedBox(height: 8),
                Text(body, style: const TextStyle(height: 1.4, fontSize: 13)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NewsHighlight extends StatelessWidget {
  const _NewsHighlight({required this.event});

  final Map<String, dynamic> event;

  @override
  Widget build(BuildContext context) {
    final title = event['title'] as String? ?? '';
    final body = event['body'] as String? ?? '';

    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.pink.withValues(alpha: 0.12),
          child: Icon(activityIconFor(event), color: AppColors.pink),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(body, style: const TextStyle(height: 1.4, fontSize: 13)),
        isThreeLine: true,
      ),
    );
  }
}
