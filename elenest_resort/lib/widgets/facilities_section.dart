import 'package:flutter/material.dart';

import '../utils/constants.dart';
import '../utils/content_image.dart';
import 'resort/resort_content_scope.dart';

/// Horizontal scroll of facility cards (rooms, cottages, event hall) — live from room_catalog.
class FacilitiesSection extends StatelessWidget {
  const FacilitiesSection({
    super.key,
    required this.onBook,
    required this.onInquire,
    this.showAllUnits = false,
  });

  final VoidCallback onBook;
  final VoidCallback onInquire;
  final bool showAllUnits;

  @override
  Widget build(BuildContext context) {
    final content = ResortContentScope.dataOf(context);
    final facilities = showAllUnits
        ? (content?.allFacilities ?? [])
        : (content?.facilityCategories ?? []);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'EXPLORE',
                  style: TextStyle(
                    fontSize: 13,
                    letterSpacing: 2,
                    color: AppColors.green,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  'Our Facilities',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 10),
                Text(
                  AppStrings.facilitiesIntro,
                  style: const TextStyle(height: 1.5, color: Colors.black87),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          if (facilities.isEmpty && (ResortContentScope.maybeOf(context)?.loading ?? false))
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (facilities.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text(
                'Facilities will appear here once configured by the resort team.',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            )
          else
            SizedBox(
              height: showAllUnits ? null : 380,
              child: showAllUnits
                  ? ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: facilities.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 16),
                      itemBuilder: (context, index) {
                        final facility = facilities[index];
                        return _FacilityCard(
                          facility: facility,
                          onAction: _isHall(facility) ? onInquire : onBook,
                          compact: false,
                        );
                      },
                    )
                  : ListView.separated(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      itemCount: facilities.length,
                      separatorBuilder: (_, __) => const SizedBox(width: 16),
                      itemBuilder: (context, index) {
                        final facility = facilities[index];
                        return _FacilityCard(
                          facility: facility,
                          onAction: _isHall(facility) ? onInquire : onBook,
                          compact: true,
                        );
                      },
                    ),
            ),
        ],
      ),
    );
  }

  static bool _isHall(Map<String, dynamic> facility) {
    final category = facility['category'] as String? ?? '';
    final type = facility['facility_type'] as String? ?? '';
    return category == 'halls' || type.toLowerCase().contains('hall');
  }
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({
    required this.facility,
    required this.onAction,
    required this.compact,
  });

  final Map<String, dynamic> facility;
  final VoidCallback onAction;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isHall = FacilitiesSection._isHall(facility);
    final name = facility['name'] as String? ?? 'Facility';
    final description = facility['description'] as String? ?? '';
    final imagePath = facility['image'] as String? ?? '';
    final defaults = _fallbackImages(facility);

    final card = Card(
      elevation: 3,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: compact ? MainAxisSize.max : MainAxisSize.min,
        children: [
          SizedBox(
            height: 150,
            child: ContentImage(
              imagePath: imagePath,
              fallbackAsset: defaults.$1,
              fallbackNetwork: defaults.$2,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 6),
                Row(
                  children: List.generate(
                    5,
                    (_) => const Icon(Icons.star, size: 16, color: Colors.amber),
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  description,
                  maxLines: compact ? 4 : null,
                  overflow: compact ? TextOverflow.ellipsis : null,
                  style: const TextStyle(height: 1.4, fontSize: 13),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    FilledButton(
                      onPressed: onAction,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.pink,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 10,
                        ),
                      ),
                      child: Text(
                        isHall ? 'INQUIRE NOW' : 'BOOK NOW',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                    const Spacer(),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          formatPhp(facilityPriceAmount(facility)),
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: AppColors.pink,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          facilityUnitLabel(facility),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (compact) {
      return SizedBox(width: 280, height: 380, child: card);
    }
    return card;
  }

  (String, String) _fallbackImages(Map<String, dynamic> facility) {
    final category = facility['category'] as String? ?? 'rooms';
    return switch (category) {
      'cottages' => ('assets/images/gallery_5.png', AppNetworkImages.cottage),
      'halls' => ('assets/images/gallery_2.png', AppNetworkImages.hall),
      _ => (AppAssets.room1, AppNetworkImages.room),
    };
  }
}
