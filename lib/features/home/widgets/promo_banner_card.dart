import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../provider/vehicle_banner_provider.dart';
import 'home_banner_image.dart';

/// First (top) Home banner: the first banner from
/// `GET /vehicle-banners?page=1&limit=20` (`banner1Url`); hidden when the
/// API has none.
class PromoBannerCard extends StatelessWidget {
  const PromoBannerCard({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleBannerProvider>();
    return HomeBannerImage(
      banner: provider.primaryBanner,
      isLoading: !provider.hasLoaded,
    );
  }
}
