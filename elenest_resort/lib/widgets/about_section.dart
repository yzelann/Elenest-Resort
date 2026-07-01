import 'package:flutter/material.dart';

import '../core/utils/responsive.dart';
import '../utils/constants.dart';
import '../utils/content_image.dart';
import '../widgets/resort/resort_content_scope.dart';

/// Welcome / about section with image and description — live from content_about profile.
class AboutSection extends StatelessWidget {
  const AboutSection({super.key, required this.onAboutUs});

  final VoidCallback onAboutUs;

  @override
  Widget build(BuildContext context) {
    final isWide = context.isDesktop;
    final content = ResortContentScope.dataOf(context);
    final name = content?.resortName ?? AppStrings.appName;
    final description = content?.description ?? AppStrings.aboutDescription;
    final imagePath = content?.profileImage;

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
                          child: ContentImage(
                            imagePath: imagePath,
                            fallbackAsset: AppAssets.about,
                            fallbackNetwork: AppNetworkImages.about,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: _AboutCopy(
                        onAboutUs: onAboutUs,
                        name: name,
                        description: description,
                      ),
                    ),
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
                        child: ContentImage(
                          imagePath: imagePath,
                          fallbackAsset: AppAssets.about,
                          fallbackNetwork: AppNetworkImages.about,
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    _AboutCopy(
                      onAboutUs: onAboutUs,
                      name: name,
                      description: description,
                    ),
                  ],
                ),
        ),
      ),
    );
  }
}

class _AboutCopy extends StatelessWidget {
  const _AboutCopy({
    required this.onAboutUs,
    required this.name,
    required this.description,
  });

  final VoidCallback onAboutUs;
  final String name;
  final String description;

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
          name,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.bold,
                color: AppColors.dark,
              ),
        ),
        const SizedBox(height: 12),
        Text(
          description,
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
