import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../utils/content_image.dart';
import '../widgets/resort/resort_content_scope.dart';

/// Rules & policies section with hero image and policy cards — live from Supabase.
class PoliciesSection extends StatelessWidget {
  const PoliciesSection({super.key, required this.onViewAll});

  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context) {
    final content = ResortContentScope.dataOf(context);
    final policies = content?.policies ?? [];
    final heroImage = policies.isNotEmpty
        ? policies.first['image_path'] as String?
        : null;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'RULES',
            style: TextStyle(
              fontSize: 13,
              letterSpacing: 2,
              color: AppColors.green,
              fontWeight: FontWeight.w600,
            ),
          ),
          Text(
            'Rules & Policy',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 8),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text(
                'Review resort house rules and guest policies for a safe, smooth, and enjoyable stay. ',
                style: TextStyle(height: 1.5),
              ),
              GestureDetector(
                onTap: onViewAll,
                child: const Text(
                  'View all policies',
                  style: TextStyle(
                    color: AppColors.pink,
                    fontWeight: FontWeight.w600,
                    decoration: TextDecoration.underline,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: SizedBox(
              height: 160,
              width: double.infinity,
              child: ContentImage(
                imagePath: heroImage,
                fallbackAsset: AppAssets.policy,
                fallbackNetwork: AppNetworkImages.policy,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (policies.isEmpty && (ResortContentScope.maybeOf(context)?.loading ?? false))
            const Center(child: CircularProgressIndicator())
          else
            ...policies.map((policy) {
              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: AppColors.green.withValues(alpha: 0.12),
                    child: Icon(policyIconFor(policy), color: AppColors.green, size: 22),
                  ),
                  title: Text(
                    policy['title'] as String? ?? '',
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(
                    policy['body'] as String? ?? '',
                    style: const TextStyle(height: 1.4, fontSize: 13),
                  ),
                  isThreeLine: true,
                ),
              );
            }),
        ],
      ),
    );
  }
}
