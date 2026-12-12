class GoodsTypeModel {
  const GoodsTypeModel({
    required this.id,
    required this.name,
    required this.value,
  });

  final String id;
  final String name;
  final String value;

  /// The catch-all type ("Other"/"Others"); choosing it asks for a description.
  bool get isOther =>
      RegExp(r'^others?$', caseSensitive: false).hasMatch(value) ||
      RegExp(r'^others?$', caseSensitive: false).hasMatch(name);

  factory GoodsTypeModel.fromJson(Map<String, dynamic> json) {
    final name =
        (json['goodsType'] ??
                json['name'] ??
                json['label'] ??
                json['title'] ??
                '')
            .toString()
            .trim();
    final value =
        (json['slug'] ??
                json['code'] ??
                json['value'] ??
                json['key'] ??
                json['goodsType'] ??
                name)
            .toString()
            .trim();
    return GoodsTypeModel(
      id: (json['id'] ?? json['_id'] ?? value).toString(),
      name: name.isEmpty ? value : name,
      value: value,
    );
  }
}
