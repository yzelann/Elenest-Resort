import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// Blog / updates section from the website homepage.
class UpdatesSection extends StatelessWidget {
  const UpdatesSection({super.key});

  @override
  Widget build(BuildContext context) {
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
          _NewsCard(
            title: 'Your Escape in Mataasnakahoy',
            meta: 'Elenest Team · Mataasnakahoy, Batangas',
            body:
                'Leave the city behind and unwind at Elenest Resort, where fresh air, open spaces, and warm Filipino hospitality welcome every guest.',
            imageUrl: AppNetworkImages.hero2,
            assetPath: AppAssets.hero2,
          ),
          _NewsCard(
            title: 'Celebrate Milestones at Elenest',
            meta: 'Elenest Team · Events & Reunions',
            body:
                'From birthdays and family reunions to corporate gatherings, our event hall and resort grounds give you a memorable place to celebrate together.',
            imageUrl: AppNetworkImages.hall,
            assetPath: 'assets/images/gallery_2.png',
          ),
          const SizedBox(height: 8),
          _NewsHighlight(
            title: 'Pool Hours & Family Fun',
            body:
                'Enjoy the Elenest swimming pool daily from 8:00 AM to 10:00 PM — perfect for families, barkada day tours, and weekend stays.',
            icon: Icons.pool,
          ),
          _NewsHighlight(
            title: 'Cottages for Day Tours',
            body:
                'Our shaded cottages near the pool area are ideal for day-use visits, shared meals, and quality time with friends and family.',
            icon: Icons.cottage,
          ),
          _NewsHighlight(
            title: 'Rooms for Restful Stays',
            body:
                'Elenest rooms are designed for comfort — cozy beds, clean private bathrooms, and a calm atmosphere for couples, families, or solo guests.',
            icon: Icons.bed,
          ),
        ],
      ),
    );
  }
}

class _NewsCard extends StatelessWidget {
  const _NewsCard({
    required this.title,
    required this.meta,
    required this.body,
    required this.imageUrl,
    required this.assetPath,
  });

  final String title;
  final String meta;
  final String body;
  final String imageUrl;
  final String assetPath;

  @override
  Widget build(BuildContext context) {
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
            child: Image.asset(
              assetPath,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) =>
                    Container(color: AppColors.dark),
              ),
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
                const SizedBox(height: 6),
                Text(
                  meta,
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                ),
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
  const _NewsHighlight({
    required this.title,
    required this.body,
    required this.icon,
  });

  final String title;
  final String body;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.pink.withValues(alpha: 0.12),
          child: Icon(icon, color: AppColors.pink),
        ),
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
        subtitle: Text(body, style: const TextStyle(height: 1.4, fontSize: 13)),
        isThreeLine: true,
      ),
    );
  }
}
