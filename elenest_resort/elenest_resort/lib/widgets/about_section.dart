import 'package:flutter/material.dart';

import '../core/utils/responsive.dart';
import '../utils/constants.dart';
import 'resort_image.dart';

/// Welcome / about section with image and description.
class AboutSection extends StatelessWidget {
  const AboutSection({super.key, required this.onAboutUs});

  final VoidCallback onAboutUs;

  @override
  Widget build(BuildContext context) {
    final isWide = context.isDesktop;

    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: context.contentHorizontalPadding,
        vertical: 24,
      ),
      child: Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: isWide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          height: 260,
                          child: ResortImage(
                            assetPath: AppAssets.about,
                            networkUrl: AppNetworkImages.about,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(child: _AboutCopy(onAboutUs: onAboutUs)),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: SizedBox(
                        height: 200,
                        width: double.infinity,
                        child: ResortImage(
                          assetPath: AppAssets.about,
                          networkUrl: AppNetworkImages.about,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _AboutCopy(onAboutUs: onAboutUs),
                  ],
                ),
        ),
      ),
    );
  }
}

class _AboutCopy extends StatelessWidget {
  const _AboutCopy({required this.onAboutUs});

  final VoidCallback onAboutUs;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          'WELCOME',
          style: TextStyle(
            fontSize: 13,
            letterSpacing: 2,
            color: AppColors.green,
            fontWeight: FontWeight.w600,
          ),
        ),
        Text(
          AppStrings.appName,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.dark,
              ),
        ),
        const SizedBox(height: 12),
        Text(
          AppStrings.aboutDescription,
          style: const TextStyle(height: 1.6, color: Colors.black87),
        ),
        const SizedBox(height: 20),
        FilledButton(
          onPressed: onAboutUs,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.pink,
            padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
          ),
          child: const Text('ABOUT US'),
        ),
      ],
    );
  }
}
