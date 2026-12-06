import 'package:flutter/material.dart';
import 'package:shimmer/shimmer.dart';

import '../../../core/constants/color_constant.dart';
import '../model/vehicle_banner.dart';

/// Shows a Home banner image from `GET /vehicle-banners`.
///
/// The banner is shown at the image's own width : height ratio, so nothing is
/// stretched or squashed (it used to be forced into a fixed 90 px strip,
/// which blurred the text). The ratio is limited to [minRatio]..[maxRatio] so
/// an unusual image cannot take over Home; outside that range the image is
/// cropped (cover) instead of distorted.
///
/// While banners or the image are loading it shows a shimmer placeholder.
/// With no banner for this slot, or when the image fails, it collapses
/// entirely — including its [bottomSpacing] — so Home has no empty gap.
class HomeBannerImage extends StatefulWidget {
  const HomeBannerImage({
    super.key,
    required this.banner,
    required this.isLoading,
    this.bottomSpacing = 20,
    this.onTap,
  });

  final VehicleBanner? banner;

  /// Banners have not been fetched yet.
  final bool isLoading;
  final double bottomSpacing;

  /// Called when the loaded banner is tapped.
  final VoidCallback? onTap;

  /// Placeholder height, and the ratio used until the image size is known.
  static const double height = 90;
  static const double defaultRatio = 3.9;
  static const double minRatio = 2.0;
  static const double maxRatio = 5.0;

  @override
  State<HomeBannerImage> createState() => _HomeBannerImageState();
}

class _HomeBannerImageState extends State<HomeBannerImage> {
  static final BorderRadius _radius = BorderRadius.circular(16);

  ImageStream? _stream;
  ImageStreamListener? _listener;
  double? _ratio;
  String _url = '';

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _resolve();
  }

  @override
  void didUpdateWidget(HomeBannerImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    _resolve();
  }

  /// Reads the image's natural size so the banner keeps its proportions.
  void _resolve() {
    final url = widget.banner?.imageUrl ?? '';
    if (url == _url) return;
    _detach();
    _url = url;
    _ratio = null;
    if (url.isEmpty) return;
    final stream = NetworkImage(
      url,
    ).resolve(createLocalImageConfiguration(context));
    final listener = ImageStreamListener((info, _) {
      final w = info.image.width.toDouble();
      final h = info.image.height.toDouble();
      if (mounted && w > 0 && h > 0) setState(() => _ratio = w / h);
    }, onError: (_, _) {});
    _stream = stream;
    _listener = listener;
    stream.addListener(listener);
  }

  void _detach() {
    final listener = _listener;
    if (listener != null) _stream?.removeListener(listener);
    _stream = null;
    _listener = null;
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = widget.banner?.imageUrl ?? '';
    if (imageUrl.isEmpty) {
      return widget.isLoading
          ? _spaced(_placeholder())
          : const SizedBox.shrink();
    }
    final ratio = (_ratio ?? HomeBannerImage.defaultRatio).clamp(
      HomeBannerImage.minRatio,
      HomeBannerImage.maxRatio,
    );
    return Image.network(
      imageUrl,
      key: ValueKey(imageUrl),
      width: double.infinity,
      fit: BoxFit.cover,
      filterQuality: FilterQuality.high,
      semanticLabel: widget.banner!.title.isEmpty ? null : widget.banner!.title,
      frameBuilder: (context, child, frame, wasSynchronouslyLoaded) =>
          frame == null && !wasSynchronouslyLoaded
          ? _spaced(_placeholder())
          : Padding(
              padding: EdgeInsets.only(bottom: widget.bottomSpacing),
              child: AspectRatio(
                aspectRatio: ratio,
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onTap,
                  child: ClipRRect(borderRadius: _radius, child: child),
                ),
              ),
            ),
      errorBuilder: (context, error, stackTrace) => const SizedBox.shrink(),
    );
  }

  Widget _spaced(Widget child) => Padding(
    padding: EdgeInsets.only(bottom: widget.bottomSpacing),
    child: AspectRatio(
      aspectRatio: _ratio ?? HomeBannerImage.defaultRatio,
      child: child,
    ),
  );

  Widget _placeholder() => Shimmer.fromColors(
    baseColor: shimmerBaseColor,
    highlightColor: shimmerHighlightColor,
    child: DecoratedBox(
      decoration: BoxDecoration(color: Colors.white, borderRadius: _radius),
    ),
  );
}
