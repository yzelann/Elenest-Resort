import '../utils/constants.dart';

enum FacilityType { room, cottage, hall }

enum PriceUnit { night, day, event }

/// Resort facility card data (rooms, cottages, event hall).
class FacilityModel {
  const FacilityModel({
    required this.type,
    required this.name,
    required this.description,
    required this.price,
    required this.priceUnit,
    required this.assetPath,
    required this.networkUrl,
  });

  final FacilityType type;
  final String name;
  final String description;
  final num price;
  final PriceUnit priceUnit;
  final String assetPath;
  final String networkUrl;

  String get displayTitle {
    switch (type) {
      case FacilityType.cottage:
        return 'Cottages';
      case FacilityType.hall:
        return 'Event Hall';
      case FacilityType.room:
        return 'Rooms';
    }
  }

  String get unitLabel {
    switch (priceUnit) {
      case PriceUnit.day:
        return 'Per Day';
      case PriceUnit.event:
        return 'Per Event';
      case PriceUnit.night:
        return 'Per Night';
    }
  }

  String get formattedPrice => formatPhp(price);

  bool get isHall => type == FacilityType.hall;

  String get ctaLabel => isHall ? 'INQUIRE NOW' : 'BOOK NOW';

  static List<FacilityModel> defaultCatalog = [
    const FacilityModel(
      type: FacilityType.room,
      name: 'Rooms',
      price: 2500,
      priceUnit: PriceUnit.night,
      assetPath: AppAssets.room1,
      networkUrl: AppNetworkImages.room,
      description:
          'Our rooms are designed for restful stays, complete with cozy beds, clean private '
          'bathrooms, and a relaxing atmosphere for couples, families, or solo guests.',
    ),
    const FacilityModel(
      type: FacilityType.cottage,
      name: 'Cottages',
      price: 1000,
      priceUnit: PriceUnit.day,
      assetPath: 'assets/images/gallery_5.png',
      networkUrl: AppNetworkImages.cottage,
      description:
          'Perfect for barkada and family gatherings, our cottages give you shaded open-air '
          'comfort near the pool area for day tours, meals, and bonding time.',
    ),
    const FacilityModel(
      type: FacilityType.hall,
      name: 'Event Hall',
      price: 10000,
      priceUnit: PriceUnit.event,
      assetPath: 'assets/images/gallery_2.png',
      networkUrl: AppNetworkImages.hall,
      description:
          'Host birthdays, reunions, corporate meetings, and special occasions in our event '
          'hall with spacious seating, elegant ambiance, and resort-style convenience.',
    ),
  ];
}
