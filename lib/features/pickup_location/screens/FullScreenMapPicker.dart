import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/common_font.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

// Add `geocoding: ^3.0.0` (or latest) to pubspec.yaml for this import.
import 'package:geocoding/geocoding.dart' as geocoding;

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../routes/app_navigator.dart';

// ^ adjust this relative import path to wherever you place this file.

/// Result handed back to whoever pushed [FullScreenMapPicker].
class PickedLocation {
  final double latitude;
  final double longitude;
  final String address;
  final String pincode;
  final String city;
  final String state;
  final String country;

  const PickedLocation({
    required this.latitude,
    required this.longitude,
    required this.address,
    this.pincode = '',
    this.city = '',
    this.state = '',
    this.country = 'India',
  });
}

class FullScreenMapPicker extends StatefulWidget {
  final LatLng initialLatLng;

  /// Optional label shown as a floating chip near the top, e.g.
  /// "Pickup Location" or "Drop Location". Pass null to omit it.
  final String? title;

  /// Text shown on the confirm button. Defaults to a generic label so the
  /// same widget reads correctly for pickup, drop, or anything else.
  final String confirmButtonLabel;

  final Color pinColor;

  const FullScreenMapPicker({
    super.key,
    required this.initialLatLng,
    this.title,
    this.confirmButtonLabel = "Confirm Location",
    this.pinColor = Colors.green,
  });

  @override
  State<FullScreenMapPicker> createState() => _FullScreenMapPickerState();
}

class _FullScreenMapPickerState extends State<FullScreenMapPicker> {
  late LatLng _selectedLatLng;
  bool _isResolvingAddress = false;
  String _resolvedAddress = "";
  String _pincode = '';
  String _city = '';
  String _state = '';
  String _country = 'India';

  @override
  void initState() {
    super.initState();
    _selectedLatLng = widget.initialLatLng;
    // Resolve an address immediately for the starting position too, so
    // the sheet isn't blank before the user drags anything.
    _reverseGeocode(_selectedLatLng);
  }

  Future<void> _reverseGeocode(LatLng position) async {
    setState(() {
      _isResolvingAddress = true;
    });

    try {
      final placemarks = await geocoding.placemarkFromCoordinates(
        position.latitude,
        position.longitude,
      );

      if (!mounted) return;

      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        final parts = [
          p.name,
          p.street,
          p.subLocality,
          p.locality,
        ].where((s) => s != null && s.trim().isNotEmpty).toSet().toList();

        setState(() {
          _resolvedAddress = parts.isNotEmpty
              ? parts.join(', ')
              : 'Unknown location';
          _isResolvingAddress = false;
          _pincode = p.postalCode ?? '';
          _city = p.locality ?? p.subAdministrativeArea ?? '';
          _state = p.administrativeArea ?? '';
          _country = p.country ?? 'India';
        });
      } else {
        setState(() {
          _resolvedAddress = _fallbackCoordText(position);
          _isResolvingAddress = false;
        });
      }
    } catch (_) {
      if (!mounted) return;
      // No network / no API key configured / etc. - fall back to raw
      // coordinates instead of leaving the sheet stuck loading forever.
      setState(() {
        _resolvedAddress = _fallbackCoordText(position);
        _isResolvingAddress = false;
      });
    }
  }

  String _fallbackCoordText(LatLng position) =>
      '${position.latitude.toStringAsFixed(5)}, ${position.longitude.toStringAsFixed(5)}';

  void _confirm() {
    AppNavigator.pop(
      context,
      PickedLocation(
        latitude: _selectedLatLng.latitude,
        longitude: _selectedLatLng.longitude,
        address: _resolvedAddress,
        pincode: _pincode,
        city: _city,
        state: _state,
        country: _country,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // No app bar - the back button floats directly on the map instead.
      body: Stack(
        children: [
          Positioned.fill(
            child: GoogleMap(
              initialCameraPosition: CameraPosition(
                target: _selectedLatLng,
                zoom: 16,
              ),
              myLocationEnabled: true,
              myLocationButtonEnabled: false,
              zoomControlsEnabled: false,
              compassEnabled: false,
              mapToolbarEnabled: false,
              onCameraMove: (CameraPosition position) {
                _selectedLatLng = position.target;
              },
              onCameraIdle: () {
                _reverseGeocode(_selectedLatLng);
              },
            ),
          ),

          // Fixed pin at the exact center of the screen - the map moves
          // underneath it as the user drags.
          IgnorePointer(
            child: Align(
              alignment: Alignment.center,
              child: Transform.translate(
                offset: const Offset(0, -20),
                child: AppImageIcon(
                  CommonImages.map_icon,
                  color: widget.pinColor,
                  size: 48,
                ),
              ),
            ),
          ),

          // Floating back button.
          Positioned(
            top: MediaQuery.of(context).padding.top + 12,
            left: MovezoLayout.pageHorizontalPadding,
            child: _RoundIconButton(
              icon: Icons.arrow_back,
              onTap: () => Navigator.pop(context),
            ),
          ),

          // Optional title chip, e.g. "Pickup Location" / "Drop Location".
          if (widget.title != null)
            Positioned(
              top: MediaQuery.of(context).padding.top + 12,
              left: 77,
              right: MovezoLayout.pageHorizontalPadding,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black26,
                        blurRadius: 8,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Text(
                    widget.title!,
                    style: const TextStyle(
                      fontSize: Fonts.sizeBold,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ),

          // Bottom sheet: resolved address + confirm button.
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: EdgeInsets.fromLTRB(
                MovezoLayout.pageHorizontalPadding,
                16,
                MovezoLayout.pageHorizontalPadding,
                MediaQuery.of(context).padding.bottom + 16,
              ),
              decoration: const BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20),
                  topRight: Radius.circular(20),
                ),
                boxShadow: movezoBottomSurfaceShadows,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _isResolvingAddress
                      ? const _AddressShimmer()
                      : Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AppImageIcon(
                              CommonImages.map_icon,
                              color: widget.pinColor,
                              size: 20,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _resolvedAddress,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: Fonts.sizeBold,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                  const SizedBox(height: 16),
                  SizedBox(
                    height: 52,
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: _isResolvingAddress ? null : _confirm,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: colorPrimary,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: Text(
                        widget.confirmButtonLabel,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoundIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _RoundIconButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: const CircleBorder(),
      elevation: 4,
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Icon(icon, color: Colors.black87, size: 22),
        ),
      ),
    );
  }
}

/// Loading shimmer shown in the bottom sheet while the dragged pin's
/// address is being reverse-geocoded.
class _AddressShimmer extends StatelessWidget {
  const _AddressShimmer();

  @override
  Widget build(BuildContext context) {
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: Colors.grey.shade300,
        borderRadius: BorderRadius.circular(6),
      ),
    );

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        bar(20, 20),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              bar(double.infinity, 14),
              const SizedBox(height: 6),
              bar(160, 14),
            ],
          ),
        ),
      ],
    );
  }
}
