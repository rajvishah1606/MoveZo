import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class PickupMap extends StatelessWidget {
  const PickupMap({super.key});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 250,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: GoogleMap(
          initialCameraPosition: const CameraPosition(
            target: LatLng(23.0225, 72.5714),
            zoom: 15,
          ),

          myLocationEnabled: true,
          myLocationButtonEnabled: false,

          zoomControlsEnabled: false,

          compassEnabled: false,

          markers: {
            Marker(
              markerId: MarkerId("pickup"),
              position: LatLng(23.0225, 72.5714),
            ),
          },
        ),
      ),
    );
  }
}
