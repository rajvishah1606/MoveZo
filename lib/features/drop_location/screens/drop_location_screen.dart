import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/constants/layout_constants.dart';
import '../../fare estimation/screens/fare_estimation_screen.dart';
import '../provider/drop_location_provider.dart';
import '../widgets/address_card.dart';
import '../widgets/drop_location_card.dart';
import '../widgets/map_preview_widget.dart';

class DropLocationScreen extends StatelessWidget {
  // Passed in from DropLoactionSave's submit. Nullable so this screen
  // still works if it's ever opened some other way (e.g. straight from
  // a "saved addresses" shortcut with nothing picked yet).
  final String? pickupAddress;
  final LatLng? pickupLatLng;
  final String? dropAddress;
  final LatLng? dropLatLng;

  const DropLocationScreen({
    super.key,
    this.pickupAddress,
    this.pickupLatLng,
    this.dropAddress,
    this.dropLatLng,
  });

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => DropLocationProvider()
        ..setRoute(
          pickupAddress: pickupAddress,
          pickupLatLng: pickupLatLng,
          dropAddress: dropAddress,
          dropLatLng: dropLatLng,
        ),
      child: Consumer<DropLocationProvider>(
        builder: (context, provider, child) {
          return Scaffold(
            backgroundColor: colorbackground,
            appBar: const CommonAppBar(
              title: "drop_location_title",
              subtitle: "drop_location_subtitle",
            ),
            body: SafeArea(
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const BouncingScrollPhysics(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: MovezoLayout.pageHorizontalPadding,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 1. Target Drop Location Header Box - now also
                          // shows pickup + drop + distance via
                          // provider.pickupAddress / currentDropLocation /
                          // distanceInKm.
                          DropLocationCard(provider: provider),
                          const SizedBox(height: 16),

                          // 2. Map Preview Box
                          const MapPreviewWidget(),
                          const SizedBox(height: 20),

                          if (provider.savedAddresses.isNotEmpty) ...[
                            // 3. Saved Address Title
                            Text(
                              "saved_address_heading".tr(),
                              style: const TextStyle(
                                fontSize: Fonts.sizeBold,
                                color: Color(0xFF1F1F1F),
                                fontWeight: FontWeight.w700,
                                fontFamily: Fonts.helveticaBold,
                              ),
                            ),
                            const SizedBox(height: 12),

                            // 4. Saved Address List
                            ListView.separated(
                              shrinkWrap: true,
                              physics: const NeverScrollableScrollPhysics(),
                              itemCount: provider.savedAddresses.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 12),
                              itemBuilder: (context, index) {
                                final address = provider.savedAddresses[index];
                                final isSelected =
                                    address.id == provider.selectedAddressId;
                                return AddressCard(
                                  address: address,
                                  isSelected: isSelected,
                                  provider: provider,
                                );
                              },
                            ),
                          ],
                          const SizedBox(height: 16),
                        ],
                      ),
                    ),
                  ),

                  // 5. Fixed Bottom CTA Button ("Find Driver")
                  Container(
                    decoration: movezoBottomSurfaceDecoration,
                    padding: const EdgeInsets.symmetric(
                      horizontal: MovezoLayout.pageHorizontalPadding,
                      vertical: 20,
                    ),
                    child: SizedBox(
                      width: double.infinity,
                      height: 54,
                      child: Container(
                        decoration: BoxDecoration(
                          gradient: primaryGradient,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            elevation: 0,
                          ),
                          onPressed: () {
                            // AppNavigator.pushRoute(
                            //   context,
                            //   MaterialPageRoute(
                            //     // TODO: FareEstimationScreen needs to
                            //     // accept these too (I don't have that
                            //     // file to edit it directly) - add
                            //     // matching constructor params there and
                            //     // wire them through the same way this
                            //     // screen does.
                            //     builder: (_) => FareEstimationScreen(
                            //       pickupAddress:
                            //       provider.pickupAddress ?? '',
                            //       dropAddress: provider.currentDropLocation,
                            //       distanceInKm: provider.distanceInKm ?? 0,
                            //     ),
                            //   ),
                            // );
                          },
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                "btn_find_driver".tr(),
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Icon(
                                Icons.arrow_forward,
                                color: Colors.white,
                                size: 20,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
