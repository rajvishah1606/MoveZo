import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../constants/color_constant.dart';

/// Vehicle artwork from the API's `imageUrl` (already resolved to a full
/// URL). Shows a shimmer while downloading and a neutral truck glyph when
/// the API sends no image or the download fails. There is no bundled
/// per-class artwork any more.
class VehicleImage extends StatelessWidget {
  const VehicleImage({
    super.key,
    required this.imageUrl,
    this.fit = BoxFit.contain,
    this.semanticLabel,
    this.color,
    this.colorBlendMode,
  });

  final String imageUrl;
  final BoxFit fit;
  final String? semanticLabel;
  final Color? color;
  final BlendMode? colorBlendMode;

  @override
  Widget build(BuildContext context) {
    if (imageUrl.trim().isEmpty) return const _VehicleImagePlaceholder();
    return Image.network(
      imageUrl,
      key: ValueKey(imageUrl),
      fit: fit,
      filterQuality: FilterQuality.high,
      semanticLabel: semanticLabel,
      color: color,
      colorBlendMode: colorBlendMode,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
          frame == null && !wasSynchronouslyLoaded
          ? Shimmer.fromColors(
              baseColor: shimmerBaseColor,
              highlightColor: shimmerHighlightColor,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const SizedBox.expand(),
              ),
            )
          : child,
      errorBuilder: (context, error, stackTrace) =>
          const _VehicleImagePlaceholder(),
    );
  }
}

class _VehicleImagePlaceholder extends StatelessWidget {
  const _VehicleImagePlaceholder();

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final side = constraints.biggest.shortestSide;
      return Center(
        child: Icon(
          Icons.local_shipping_outlined,
          size: side.isFinite ? (side * 0.6).clamp(12.0, 64.0) : 32,
          color: Colors.grey.shade400,
        ),
      );
    },
  );
}
