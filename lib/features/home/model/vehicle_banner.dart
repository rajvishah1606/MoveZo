import '../../../core/utils/image_url_resolver.dart';

/// A Home promo banner from `GET /vehicle-banners`.
class VehicleBanner {
  const VehicleBanner({
    required this.id,
    required this.imageUrl,
    this.title = '',
    this.type = '',
    this.isDiscount = false,
    this.sortOrder = 0,
  });

  final String id;
  final String imageUrl;
  final String title;
  final String type;
  final bool isDiscount;
  final int sortOrder;

  static VehicleBanner? fromJson(Map<String, dynamic> json) {
    final image = _firstString(json, const [
      'imageUrl',
      'image',
      'bannerImage',
      'bannerUrl',
      'url',
      'mediaUrl',
    ]);
    final imageUrl = ImageUrlResolver.resolve(image);
    if (imageUrl.isEmpty) return null;

    final type = _firstString(json, const [
      'type',
      'bannerType',
      'category',
    ]).toLowerCase();
    final title = _firstString(json, const ['title', 'name']);
    final discountValue =
        json['discount'] ??
        json['discountPercent'] ??
        json['discountPercentage'] ??
        json['discountAmount'];
    final isDiscount =
        json['isDiscount'] == true ||
        type.contains('discount') ||
        type.contains('offer') ||
        (discountValue is num && discountValue > 0) ||
        (discountValue is String && (num.tryParse(discountValue) ?? 0) > 0);

    return VehicleBanner(
      id: '${json['id'] ?? json['_id'] ?? ''}',
      imageUrl: imageUrl,
      title: title,
      type: type,
      isDiscount: isDiscount,
      sortOrder: _toInt(
        json['sortOrder'] ??
            json['displayOrder'] ??
            json['order'] ??
            json['position'],
      ),
    );
  }

  /// Parses the list response, accepting `data` as a list or as an object
  /// holding `banners`/`items`, and drops inactive banners.
  ///
  /// The live API returns records carrying two images, `banner1Url` (Home's
  /// top banner) and `banner2Url` (the lower banner); each such record is
  /// expanded into those two banners in that order.
  static List<VehicleBanner> listFromResponse(dynamic response) {
    dynamic data = response is Map ? response['data'] ?? response : response;
    if (data is Map) data = data['banners'] ?? data['items'] ?? data['rows'];
    if (data is! List) return const [];

    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .where((item) => item['isActive'] != false && item['active'] != false)
        .expand(_slotImages)
        .map(VehicleBanner.fromJson)
        .whereType<VehicleBanner>()
        .toList();
  }

  static const _slotKeys = ['banner1Url', 'banner2Url'];

  /// Splits a `banner1Url`/`banner2Url` record into one entry per image;
  /// other records pass through unchanged.
  static Iterable<Map<String, dynamic>> _slotImages(Map<String, dynamic> item) {
    if (!_slotKeys.any(item.containsKey)) return [item];
    return _slotKeys
        .map((key) => item[key])
        .whereType<String>()
        .where((url) => url.trim().isNotEmpty)
        .map((url) => {...item, 'imageUrl': url});
  }

  static String _firstString(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final value = json[key];
      if (value is String && value.trim().isNotEmpty) return value.trim();
    }
    return '';
  }

  static int _toInt(dynamic value) {
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }
}
