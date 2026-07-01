import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../utils/content_image.dart';
import '../widgets/contact_section.dart';
import '../widgets/facilities_section.dart';
import '../widgets/policies_section.dart';
import '../widgets/resort/resort_content_scope.dart';

/// About Us — hero, stats, story, highlights, contact, and social links.
class AboutUsScreen extends StatelessWidget {
  const AboutUsScreen({super.key, this.onBook});

  final VoidCallback? onBook;

  static const _stats = [
    ('4.9', 'Rating'),
    ('420+', 'Reviews'),
    ('10yr', 'Experience'),
    ('6', 'Facilities'),
  ];

  @override
  Widget build(BuildContext context) {
    final content = ResortContentScope.dataOf(context);
    final name = content?.resortName ?? AppStrings.appName;
    final location = content?.location ?? AppStrings.location;
    final description = content?.description ?? AppStrings.aboutDescription;
    final stories = content?.stories ?? [];
    final credentials = content?.credentials ?? [];
    final imagePath = content?.profileImage;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('About Us')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          SizedBox(
            height: 200,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ContentImage(
                  imagePath: imagePath,
                  fallbackAsset: AppAssets.about,
                  fallbackNetwork: AppNetworkImages.about,
                ),
                Container(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.black.withValues(alpha: 0.1),
                        Colors.black.withValues(alpha: 0.55),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                      ),
                      Text(
                        location,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: _stats.map((s) {
                    return Column(
                      children: [
                        Text(
                          s.$1,
                          style: const TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                            color: AppColors.pink,
                          ),
                        ),
                        Text(s.$2, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                      ],
                    );
                  }).toList(),
                ),
              ),
            ),
          ),
          if (stories.isNotEmpty)
            ...stories.map((story) => _StoryBlock(story: story))
          else
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'OUR STORY',
                    style: TextStyle(
                      letterSpacing: 1.5,
                      color: AppColors.green,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(description, style: const TextStyle(height: 1.6)),
                ],
              ),
            ),
          if (credentials.isNotEmpty) ...[
            const SizedBox(height: 24),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Resort Highlights',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(height: 12),
            ...credentials.map(
              (c) => Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
                child: Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.pink.withValues(alpha: 0.12),
                      child: const Icon(Icons.verified, color: AppColors.pink),
                    ),
                    title: Text(
                      c['title'] as String? ?? '',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    subtitle: Text(
                      c['body'] as String? ?? '',
                      style: const TextStyle(height: 1.4),
                    ),
                    isThreeLine: true,
                  ),
                ),
              ),
            ),
          ],
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Follow Us', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  children: [
                    _SocialChip(Icons.facebook, 'Facebook'),
                    _SocialChip(Icons.camera_alt, 'Instagram'),
                    _SocialChip(Icons.music_note, 'TikTok'),
                  ],
                ),
                if (onBook != null) ...[
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: onBook,
                      child: const Text('BOOK YOUR STAY'),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _StoryBlock extends StatelessWidget {
  const _StoryBlock({required this.story});

  final Map<String, dynamic> story;

  @override
  Widget build(BuildContext context) {
    final title = story['title'] as String? ?? 'OUR STORY';
    final body = story['body'] as String? ?? '';
    final imagePath = story['image_path'] as String? ?? '';

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (imagePath.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox(
                  height: 160,
                  width: double.infinity,
                  child: ContentImage(
                    imagePath: imagePath,
                    fallbackAsset: AppAssets.about,
                    fallbackNetwork: AppNetworkImages.about,
                  ),
                ),
              ),
            ),
          Text(
            title.toUpperCase(),
            style: const TextStyle(
              letterSpacing: 1.5,
              color: AppColors.green,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 8),
          Text(body, style: const TextStyle(height: 1.6)),
        ],
      ),
    );
  }
}

class _SocialChip extends StatelessWidget {
  const _SocialChip(this.icon, this.label);

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      avatar: Icon(icon, size: 18, color: AppColors.pink),
      label: Text(label),
      onPressed: () {},
    );
  }
}

/// FAQ screen — live from content_faqs.
class FaqScreen extends StatelessWidget {
  const FaqScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final content = ResortContentScope.dataOf(context);
    final faqs = content?.faqs ?? [];

    return Scaffold(
      appBar: AppBar(title: const Text("FAQ's")),
      body: faqs.isEmpty && (ResortContentScope.maybeOf(context)?.loading ?? false)
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: faqs
                  .map(
                    (f) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ExpansionTile(
                        title: Text(
                          f['title'] as String? ?? '',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                f['body'] as String? ?? '',
                                style: const TextStyle(height: 1.5),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                  .toList(),
            ),
    );
  }
}

/// Activities and events — live from content_activities.
class ActivitiesScreen extends StatelessWidget {
  const ActivitiesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final content = ResortContentScope.dataOf(context);
    final activities = content?.activities ?? [];

    return Scaffold(
      appBar: AppBar(title: const Text('Activities & Events')),
      body: activities.isEmpty && (ResortContentScope.maybeOf(context)?.loading ?? false)
          ? const Center(child: CircularProgressIndicator())
          : ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: activities.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) {
                final activity = activities[i];
                final title = activity['title'] as String? ?? '';
                final body = activity['body'] as String? ?? '';
                final dateLabel = activity['date_label'] as String? ?? '';
                final badge = activity['badge_label'] as String? ?? '';
                final imagePath = activity['image_path'] as String? ?? '';
                final meta = [badge, dateLabel].where((s) => s.isNotEmpty).join(' · ');

                return Card(
                  clipBehavior: Clip.antiAlias,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (imagePath.isNotEmpty)
                        SizedBox(
                          height: 140,
                          width: double.infinity,
                          child: ContentImage(
                            imagePath: imagePath,
                            fallbackAsset: AppAssets.hero2,
                            fallbackNetwork: AppNetworkImages.hero2,
                          ),
                        ),
                      ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.green.withValues(alpha: 0.12),
                          child: Icon(activityIconFor(activity), color: AppColors.green),
                        ),
                        title: Text(title, style: const TextStyle(fontWeight: FontWeight.bold)),
                        subtitle: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            if (meta.isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(bottom: 4),
                                child: Text(meta, style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
                              ),
                            Text(body, style: const TextStyle(height: 1.4)),
                          ],
                        ),
                        isThreeLine: true,
                      ),
                    ],
                  ),
                );
              },
            ),
    );
  }
}

/// Contact Us — location, phone, email, and message form.
class ContactUsScreen extends StatelessWidget {
  const ContactUsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final content = ResortContentScope.dataOf(context);
    final location = content?.location ?? AppStrings.location;
    final phone = content?.phone ?? AppStrings.phone;
    final email = content?.email ?? AppStrings.email;

    return Scaffold(
      appBar: AppBar(title: const Text('Contact Us')),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Get in Touch', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18)),
                    const SizedBox(height: 12),
                    _ContactRow(Icons.location_on, location),
                    _ContactRow(Icons.phone, phone),
                    _ContactRow(Icons.email, email),
                    const SizedBox(height: 12),
                    const Text(
                      'We\'re here to assist with bookings, events, and inquiries. '
                      'Reach out anytime and our team will respond as soon as possible.',
                      style: TextStyle(height: 1.5),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const ContactSection(),
        ],
      ),
    );
  }
}

class _ContactRow extends StatelessWidget {
  const _ContactRow(this.icon, this.text);

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, color: AppColors.pink, size: 20),
          const SizedBox(width: 10),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }
}

/// Facilities listing screen — all bookable units from room_catalog.
class FacilitiesScreen extends StatelessWidget {
  const FacilitiesScreen({super.key, this.onBook});

  final VoidCallback? onBook;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Facilities')),
      body: ListView(
        children: [
          FacilitiesSection(
            onBook: onBook ?? () {},
            onInquire: () {},
            showAllUnits: true,
          ),
        ],
      ),
    );
  }
}

/// Policies screen.
class PoliciesScreen extends StatelessWidget {
  const PoliciesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rules & Policies')),
      body: ListView(
        children: [
          PoliciesSection(onViewAll: () {}),
        ],
      ),
    );
  }
}

/// Services overview.
class ServicesScreen extends StatelessWidget {
  const ServicesScreen({super.key});

  static const _services = [
    ('Room Stays', 'Overnight accommodations with cozy beds and private bathrooms.', Icons.bed),
    ('Day-Use Cottages', 'Shaded cottages for barkada and family day tours.', Icons.cottage),
    ('Event Hall Rental', 'Birthdays, reunions, and corporate meetings.', Icons.event),
    ('Pool Access', 'Swimming pool for registered guests and day visitors.', Icons.pool),
    ('Catering Coordination', 'Meal setups and event food arrangements on request.', Icons.restaurant_menu),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Services')),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _services.length,
        itemBuilder: (context, i) {
          final s = _services[i];
          return Card(
            margin: const EdgeInsets.only(bottom: 10),
            child: ListTile(
              leading: Icon(s.$3, color: AppColors.pink),
              title: Text(s.$1, style: const TextStyle(fontWeight: FontWeight.bold)),
              subtitle: Text(s.$2),
              isThreeLine: true,
            ),
          );
        },
      ),
    );
  }
}

/// Privacy policy page.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final email = ResortContentScope.dataOf(context)?.email ?? AppStrings.email;

    return Scaffold(
      appBar: AppBar(title: const Text('Privacy Policy')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Text(
          'Elenest Resort respects your privacy. Personal information collected during booking '
          'or account registration is used only to process reservations, improve guest services, '
          'and communicate about your stay. We do not sell your data to third parties. '
          'Contact us at $email for data requests or account deletion.',
          style: const TextStyle(height: 1.6),
        ),
      ),
    );
  }
}

/// Our Story — live story cards from content_about.
class OurStoryScreen extends StatelessWidget {
  const OurStoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final content = ResortContentScope.dataOf(context);
    final stories = content?.stories ?? [];
    final description = content?.description ?? AppStrings.aboutDescription;

    return Scaffold(
      appBar: AppBar(title: const Text('Our Story')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (stories.isNotEmpty)
            ...stories.map((story) {
              final imagePath = story['image_path'] as String? ?? '';
              return Padding(
                padding: const EdgeInsets.only(bottom: 20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (imagePath.isNotEmpty)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: SizedBox(
                          height: 180,
                          width: double.infinity,
                          child: ContentImage(
                            imagePath: imagePath,
                            fallbackAsset: AppAssets.hero2,
                            fallbackNetwork: AppNetworkImages.hero2,
                          ),
                        ),
                      ),
                    if (imagePath.isNotEmpty) const SizedBox(height: 20),
                    Text(
                      story['title'] as String? ?? '',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 12),
                    Text(story['body'] as String? ?? '', style: const TextStyle(height: 1.6)),
                  ],
                ),
              );
            })
          else ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: SizedBox(
                height: 180,
                child: ContentImage(
                  imagePath: content?.profileImage,
                  fallbackAsset: AppAssets.hero2,
                  fallbackNetwork: AppNetworkImages.hero2,
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'Born in Mataasnakahoy, Batangas',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            Text(description, style: const TextStyle(height: 1.6)),
          ],
        ],
      ),
    );
  }
}
