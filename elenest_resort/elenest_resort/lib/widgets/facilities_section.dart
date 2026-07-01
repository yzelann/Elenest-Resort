import 'package:flutter/material.dart';

import '../models/facility_model.dart';
import '../utils/constants.dart';
import 'resort_image.dart';

/// Horizontal scroll of facility cards (rooms, cottages, event hall).
class FacilitiesSection extends StatelessWidget {
  const FacilitiesSection({
    super.key,
    required this.onBook,
    required this.onInquire,
  });

  final VoidCallback onBook;
  final VoidCallback onInquire;

  @override
  Widget build(BuildContext context) {
    final facilities = FacilityModel.defaultCatalog;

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
          SizedBox(
            height: 380,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: facilities.length,
              separatorBuilder: (_, __) => const SizedBox(width: 16),
              itemBuilder: (context, index) {
                final facility = facilities[index];
                return _FacilityCard(
                  facility: facility,
                  onAction: facility.isHall ? onInquire : onBook,
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({required this.facility, required this.onAction});

  final FacilityModel facility;
  final VoidCallback onAction;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 280,
      child: Card(
        elevation: 3,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: 150,
              child: ResortImage(
                assetPath: facility.assetPath,
                networkUrl: facility.networkUrl,
              ),
            ),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      facility.displayTitle,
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
                    Expanded(
                      child: Text(
                        facility.description,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(height: 1.4, fontSize: 13),
                      ),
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
                            facility.ctaLabel,
                            style: const TextStyle(fontSize: 12),
                          ),
                        ),
                        const Spacer(),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Text(
                              facility.formattedPrice,
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                color: AppColors.pink,
                                fontSize: 16,
                              ),
                            ),
                            Text(
                              facility.unitLabel,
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
            ),
          ],
        ),
      ),
    );
  }
}
