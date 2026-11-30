import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../provider/vehicle_banner_provider.dart';
import 'home_banner_image.dart';

/// Lower Home banner (`banner2Url`); hidden when the API has none.
class SecondaryPromoBannerBox extends StatelessWidget {
  const SecondaryPromoBannerBox({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<VehicleBannerProvider>();
    return HomeBannerImage(
      banner: provider.secondaryBanner,
      isLoading: !provider.hasLoaded,
    );
  }
}
