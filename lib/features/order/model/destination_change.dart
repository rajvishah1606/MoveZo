/// One mid-trip destination change from the trip summary's
/// `destinationChanges` list (or `GET /trips/{id}/destination-changes`).
/// Amounts are INR major units; missing values stay null.
class DestinationChange {
  const DestinationChange({
    this.previousAddress,
    this.newAddress,
    this.charge,
    this.fareAmount,
    this.at,
  });

  final String? previousAddress;
  final String? newAddress;

  /// `destinationChangeCharge`, rupees.
  final double? charge;

  /// The revised trip fare after this change, rupees.
  final double? fareAmount;
  final DateTime? at;

  factory DestinationChange.fromJson(Map<String, dynamic> json) {
    String? address(dynamic value) {
      final text = value is Map
          ? value['address']?.toString().trim()
          : value?.toString().trim();
      return text == null || text.isEmpty ? null : text;
    }

    double? number(dynamic value) =>
        value is num ? value.toDouble() : double.tryParse('${value ?? ''}');

    return DestinationChange(
      previousAddress: address(
        json['previousDestination'] ?? json['previousAddress'],
      ),
      newAddress: address(json['newDestination'] ?? json['newAddress']),
      charge: number(json['destinationChangeCharge'] ?? json['charge']),
      fareAmount: number(json['fareAmount']),
      at: DateTime.tryParse(
        '${json['createdAt'] ?? json['updatedAt'] ?? ''}',
      )?.toLocal(),
    );
  }

  /// The chronological list from a trip payload (oldest first).
  static List<DestinationChange> listFrom(dynamic value) {
    if (value is! List) return const [];
    final items = [
      for (final item in value)
        if (item is Map)
          DestinationChange.fromJson(
            item.map((key, v) => MapEntry(key.toString(), v)),
          ),
    ];
    items.sort(
      (a, b) => (a.at ?? DateTime.fromMillisecondsSinceEpoch(0)).compareTo(
        b.at ?? DateTime.fromMillisecondsSinceEpoch(0),
      ),
    );
    return items;
  }
}
