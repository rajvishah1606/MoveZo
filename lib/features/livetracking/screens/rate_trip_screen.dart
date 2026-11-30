import 'package:flutter/material.dart';

import '../../office_shifting/screens/office_shifting_operations_screens.dart';

/// Shared entry point retained for existing routes. The shifting modules use
/// one rating implementation so the Figma-aligned layout cannot drift.
class RateTripScreen extends StatelessWidget {
  const RateTripScreen({this.tripId, super.key});

  /// The completed trip to rate; falls back to the route arguments or the
  /// booking being tracked.
  final int? tripId;

  @override
  Widget build(BuildContext context) => OfficeRateTripScreen(tripId: tripId);
}
