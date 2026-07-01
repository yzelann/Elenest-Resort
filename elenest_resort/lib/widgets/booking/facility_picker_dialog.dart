import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/utils/responsive.dart';
import '../../utils/constants.dart';
import '../resort_image.dart';

/// Modal for choosing a room, cottage, or event hall after picking a check-in date.
class FacilityPickerDialog extends StatefulWidget {
  const FacilityPickerDialog({
    super.key,
    required this.checkIn,
    required this.facilities,
    required this.unavailableIds,
    this.initialSelection,
  });

  final DateTime checkIn;
  final List<Map<String, dynamic>> facilities;
  final Set<String> unavailableIds;
  final Map<String, dynamic>? initialSelection;

  static Future<Map<String, dynamic>?> show({
    required BuildContext context,
    required DateTime checkIn,
    required List<Map<String, dynamic>> facilities,
    required Set<String> unavailableIds,
    Map<String, dynamic>? initialSelection,
  }) {
    return showDialog<Map<String, dynamic>>(
      context: context,
      barrierColor: Colors.black54,
      builder: (ctx) => FacilityPickerDialog(
        checkIn: checkIn,
        facilities: facilities,
        unavailableIds: unavailableIds,
        initialSelection: initialSelection,
      ),
    );
  }

  @override
  State<FacilityPickerDialog> createState() => _FacilityPickerDialogState();
}

class _FacilityPickerDialogState extends State<FacilityPickerDialog> {
  static const _headerColor = Color(0xFFB03050);
  static final _displayDate = DateFormat('EEE, d MMM yyyy');

  Map<String, dynamic>? _selected;

  @override
  void initState() {
    super.initState();
    _selected = widget.initialSelection;
  }

  List<_FacilitySection> _buildSections() {
    final rooms = widget.facilities.where((f) => f['category'] == 'rooms').toList();
    final cottages =
        widget.facilities.where((f) => f['category'] == 'cottages').toList();
    final halls =
        widget.facilities.where((f) => f['category'] == 'halls').toList();

    final sections = <_FacilitySection>[];

    void addRoomSubgroups() {
      final small =
          rooms.where((r) => r['subcategory'] == 'Small Rooms').toList();
      final big = rooms.where((r) => r['subcategory'] == 'Big Rooms').toList();
      final couple =
          rooms.where((r) => r['subcategory'] == 'Couple Rooms').toList();
      final uncategorized = rooms
          .where(
            (r) =>
                r['subcategory'] != 'Small Rooms' &&
                r['subcategory'] != 'Big Rooms' &&
                r['subcategory'] != 'Couple Rooms',
          )
          .toList();
      if (small.isNotEmpty) {
        sections.add(_FacilitySection(
          categoryLabel: sections.isEmpty ? 'ROOMS' : null,
          subcategoryLabel: 'Small Rooms',
          units: small,
        ));
      }
      if (big.isNotEmpty) {
        sections.add(_FacilitySection(
          categoryLabel: sections.isEmpty ? 'ROOMS' : null,
          subcategoryLabel: 'Big Rooms',
          units: big,
        ));
      }
      if (couple.isNotEmpty) {
        sections.add(_FacilitySection(
          categoryLabel: sections.isEmpty ? 'ROOMS' : null,
          subcategoryLabel: 'Couple Rooms',
          units: couple,
        ));
      }
      if (uncategorized.isNotEmpty) {
        sections.add(_FacilitySection(
          categoryLabel: sections.isEmpty ? 'ROOMS' : null,
          subcategoryLabel: null,
          units: uncategorized,
        ));
      }
    }

    addRoomSubgroups();

    if (cottages.isNotEmpty) {
      sections.add(_FacilitySection(
        categoryLabel: 'COTTAGES',
        subcategoryLabel: null,
        units: cottages,
      ));
    }
    if (halls.isNotEmpty) {
      sections.add(_FacilitySection(
        categoryLabel: 'EVENT HALLS',
        subcategoryLabel: null,
        units: halls,
      ));
    }

    if (sections.isEmpty) {
      sections.add(_FacilitySection(
        categoryLabel: 'FACILITIES',
        subcategoryLabel: null,
        units: widget.facilities,
      ));
    }

    return sections;
  }

  String _priceLabel(Map<String, dynamic> unit) {
    final price = formatPhp((unit['price'] as num?) ?? 0);
    switch (unit['price_unit'] as String? ?? 'night') {
      case 'day':
        return '$price / day';
      case 'event':
        return '$price / event';
      default:
        return '$price / night';
    }
  }

  String _imageFor(Map<String, dynamic> unit) {
    final image = unit['image'] as String? ?? '';
    if (image.startsWith('http://') || image.startsWith('https://')) {
      return image;
    }

    switch (unit['category'] as String? ?? 'rooms') {
      case 'cottages':
        return AppNetworkImages.cottage;
      case 'halls':
        return AppNetworkImages.hall;
      default:
        return AppNetworkImages.room;
    }
  }

  @override
  Widget build(BuildContext context) {
    final sections = _buildSections();
    final maxHeight = MediaQuery.sizeOf(context).height * 0.88;
    final maxWidth = context.isMobile ? 420.0 : 560.0;
    final columns = context.isMobile ? 2 : 3;

    return Dialog(
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth, maxHeight: maxHeight),
        child: Column(
          children: [
            Container(
              width: double.infinity,
              color: _headerColor,
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Select a facility',
                    style: GoogleFonts.playfairDisplay(
                      fontSize: 26,
                      fontWeight: FontWeight.w700,
                      color: Colors.black,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_displayDate.format(widget.checkIn)} · pick check-out on the calendar',
                    style: GoogleFonts.poppins(
                      fontSize: 13,
                      color: Colors.black87,
                    ),
                  ),
                  const SizedBox(height: 10),
                  RichText(
                    text: TextSpan(
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        height: 1.45,
                        color: Colors.black87,
                      ),
                      children: const [
                        TextSpan(text: 'Choose '),
                        TextSpan(
                          text: 'one',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text:
                              ' room, cottage, or event hall. Units already booked for your dates are marked ',
                        ),
                        TextSpan(
                          text: 'Unavailable',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        TextSpan(
                          text: '. Your choice is locked after you confirm.',
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ColoredBox(
                color: Colors.white,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  children: [
                    if (widget.facilities.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 32),
                        child: Text(
                          'No facilities are available right now. Please try again later.',
                          textAlign: TextAlign.center,
                          style: GoogleFonts.poppins(
                            fontSize: 14,
                            color: Colors.grey.shade600,
                            height: 1.45,
                          ),
                        ),
                      )
                    else
                      for (final section in sections) ...[
                      if (section.categoryLabel != null) ...[
                        Text(
                          section.categoryLabel!,
                          style: GoogleFonts.poppins(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 1.2,
                            color: Colors.grey.shade500,
                          ),
                        ),
                        const SizedBox(height: 8),
                      ],
                      if (section.subcategoryLabel != null) ...[
                        Text(
                          section.subcategoryLabel!,
                          style: GoogleFonts.poppins(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      GridView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: columns,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                          childAspectRatio: 0.72,
                        ),
                        itemCount: section.units.length,
                        itemBuilder: (context, index) {
                          final unit = section.units[index];
                          return _FacilityCard(
                            unit: unit,
                            priceLabel: _priceLabel(unit),
                            imageUrl: _imageFor(unit),
                            selected: _selected?['id'] == unit['id'],
                            unavailable: widget.unavailableIds
                                .contains(unit['id']?.toString()),
                            onTap: () {
                              if (widget.unavailableIds
                                  .contains(unit['id']?.toString())) {
                                return;
                              }
                              setState(() => _selected = unit);
                            },
                          );
                        },
                      ),
                      const SizedBox(height: 18),
                    ],
                  ],
                ),
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton(
                  onPressed: _selected == null
                      ? null
                      : () => Navigator.pop(context, _selected),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.pink.withValues(alpha: 0.55),
                    disabledBackgroundColor: Colors.grey.shade300,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                  ),
                  child: Text(
                    'Confirm selection',
                    style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FacilitySection {
  const _FacilitySection({
    required this.categoryLabel,
    required this.subcategoryLabel,
    required this.units,
  });

  final String? categoryLabel;
  final String? subcategoryLabel;
  final List<Map<String, dynamic>> units;
}

class _FacilityCard extends StatelessWidget {
  const _FacilityCard({
    required this.unit,
    required this.priceLabel,
    required this.imageUrl,
    required this.selected,
    required this.unavailable,
    required this.onTap,
  });

  final Map<String, dynamic> unit;
  final String priceLabel;
  final String imageUrl;
  final bool selected;
  final bool unavailable;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final borderColor = selected
        ? AppColors.pink
        : unavailable
            ? Colors.grey.shade300
            : Colors.grey.shade200;

    return Material(
      color: selected
          ? AppColors.pink.withValues(alpha: 0.06)
          : unavailable
              ? Colors.grey.shade50
              : Colors.white,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        onTap: unavailable ? null : onTap,
        borderRadius: BorderRadius.circular(10),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: borderColor,
              width: selected ? 2 : 1,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: AppColors.pink.withValues(alpha: 0.25),
                      blurRadius: 8,
                      spreadRadius: 1,
                    ),
                  ]
                : null,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                flex: 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    ResortImage(
                      assetPath: AppAssets.room1,
                      networkUrl: imageUrl,
                      borderRadius: const BorderRadius.vertical(
                        top: Radius.circular(9),
                      ),
                    ),
                    if (unavailable)
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.45),
                          borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(9),
                          ),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          'Unavailable',
                          style: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      unit['name'] as String? ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.poppins(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: unavailable ? Colors.grey : Colors.black87,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      priceLabel,
                      style: GoogleFonts.poppins(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: unavailable ? Colors.grey : AppColors.pink,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
