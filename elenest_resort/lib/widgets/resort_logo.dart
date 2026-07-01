import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// Brand logo — uses bundled asset when available, otherwise network / icon.
class ResortLogo extends StatelessWidget {
  const ResortLogo({
    super.key,
    this.height = 32,
    this.maxWidth,
    this.iconColor,
    this.tintWhite = false,
  });

  final double height;
  final double? maxWidth;
  final Color? iconColor;
  final bool tintWhite;

  @override
  Widget build(BuildContext context) {
    final fallback = Icon(
      Icons.spa,
      size: height * 0.9,
      color: iconColor ?? (tintWhite ? Colors.white : AppColors.pink),
    );

    Widget logo = Image.asset(
      AppAssets.logo,
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) {
        if (AppAssets.hasBundledImages) {
          return _networkOrIcon(fallback);
        }
        return fallback;
      },
    );

    if (maxWidth != null) {
      logo = ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth!, maxHeight: height),
        child: logo,
      );
    }

    return logo;
  }

  Widget _networkOrIcon(Widget fallback) {
    return Image.network(
      AppNetworkImages.logo,
      height: height,
      fit: BoxFit.contain,
      errorBuilder: (_, __, ___) => fallback,
    );
  }
}
