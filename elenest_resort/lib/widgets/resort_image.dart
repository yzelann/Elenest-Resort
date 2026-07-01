import 'package:flutter/material.dart';

import '../utils/constants.dart';

/// Loads a local asset when bundled, otherwise uses the network URL directly.
class ResortImage extends StatelessWidget {
  const ResortImage({
    super.key,
    required this.assetPath,
    required this.networkUrl,
    this.fit = BoxFit.cover,
    this.borderRadius,
  });

  final String assetPath;
  final String networkUrl;
  final BoxFit fit;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final Widget image;
    if (AppAssets.hasBundledImages) {
      image = Image.asset(
        assetPath,
        fit: fit,
        errorBuilder: (_, __, ___) => _networkImage(),
      );
    } else {
      image = _networkImage();
    }

    if (borderRadius != null) {
      return ClipRRect(borderRadius: borderRadius!, child: image);
    }
    return image;
  }

  Widget _networkImage() {
    return Image.network(
      networkUrl,
      fit: fit,
      loadingBuilder: (context, child, progress) {
        if (progress == null) return child;
        return _Placeholder(
          borderRadius: borderRadius,
          child: const Center(
            child: SizedBox(
              width: 28,
              height: 28,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        );
      },
      errorBuilder: (_, __, ___) => _Placeholder(borderRadius: borderRadius),
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({this.borderRadius, this.child});

  final BorderRadius? borderRadius;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF3D3D4A), Color(0xFF22222B)],
        ),
      ),
      child: child ??
          const Center(
            child: Icon(Icons.landscape, color: Colors.white38, size: 48),
          ),
    );
  }
}
