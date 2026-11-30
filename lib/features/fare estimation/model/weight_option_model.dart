class WeightOptionModel {
  const WeightOptionModel({
    required this.id,
    required this.label,
    required this.weightKg,
  });

  final String id;
  final String label;
  final double weightKg;

  factory WeightOptionModel.fromJson(Map<String, dynamic> json) {
    final explicitLabel =
        (json['label'] ??
                json['name'] ??
                json['title'] ??
                json['displayLabel'] ??
                json['weightLabel'] ??
                '')
            .toString()
            .trim();
    final rawWeight =
        json['weightKg'] ??
        json['maxWeightKg'] ??
        json['maxKg'] ??
        json['minWeightKg'] ??
        json['minKg'] ??
        json['value'] ??
        json['weight'];
    final parsedWeight = rawWeight is num
        ? rawWeight.toDouble()
        : double.tryParse(rawWeight?.toString() ?? '') ??
              double.tryParse(
                RegExp(r'\d+(?:\.\d+)?').firstMatch(explicitLabel)?.group(0) ??
                    '',
              ) ??
              0;
    final label = explicitLabel.isNotEmpty
        ? explicitLabel
        : '${_compactNumber(parsedWeight)} kg';
    return WeightOptionModel(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      label: label,
      weightKg: parsedWeight,
    );
  }

  static String _compactNumber(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();
}
