import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

class MapPreviewWidget extends StatelessWidget {
  final LatLng initialTarget;

  const MapPreviewWidget({
    super.key,
    this.initialTarget = const LatLng(23.0225, 72.5714), // Ahmedabad
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: SizedBox(
        height: 180,
        width: double.infinity,
        child: GoogleMap(
          initialCameraPosition: CameraPosition(
            target: initialTarget,
            zoom: 14,
          ),
          myLocationEnabled: true,
          myLocationButtonEnabled: false,
          zoomControlsEnabled: false,
          compassEnabled: false,
          markers: {
            Marker(markerId: const MarkerId("drop"), position: initialTarget),
          },
        ),
      ),
    );
  }
}
