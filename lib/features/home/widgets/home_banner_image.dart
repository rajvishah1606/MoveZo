import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/constants/color_constant.dart';
import '../model/vehicle_banner.dart';

/// Shows a Home banner image from `GET /vehicle-banners`.
///
/// While banners or the image are loading it shows a shimmer placeholder.
/// With no banner for this slot, or when the image fails, it collapses
/// entirely — including its [bottomSpacing] — so Home has no empty gap.
class HomeBannerImage extends StatelessWidget {
  const HomeBannerImage({
    super.key,
    required this.banner,
    required this.isLoading,
    this.bottomSpacing = 20,
  });

  final VehicleBanner? banner;

  /// Banners have not been fetched yet.
  final bool isLoading;
  final double bottomSpacing;

  static const double height = 90;
  static final BorderRadius _radius = BorderRadius.circular(16);

  @override
  Widget build(BuildContext context) {
    final imageUrl = banner?.imageUrl ?? '';
    if (imageUrl.isEmpty) {
      return isLoading ? _spaced(_placeholder()) : const SizedBox.shrink();
    }

    return Image.network(
      imageUrl,
      key: ValueKey(imageUrl),
      width: double.infinity,
      height: height,
      fit: BoxFit.fill,
      semanticLabel: banner!.title.isEmpty ? null : banner!.title,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) => _spaced(
        frame == null && !wasSynchronouslyLoaded
            ? _placeholder()
            : ClipRRect(borderRadius: _radius, child: child),
      ),
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );
  }

  Widget _spaced(Widget child) => Padding(
    padding: EdgeInsets.only(bottom: bottomSpacing),
    child: SizedBox(width: double.infinity, height: height, child: child),
  );

  Widget _placeholder() => Shimmer.fromColors(
    baseColor: shimmerBaseColor,
    highlightColor: shimmerHighlightColor,
    child: DecoratedBox(
      decoration: BoxDecoration(color: Colors.white, borderRadius: _radius),
    ),
  );
}
