import '../constants/api_endpoints.dart';
import 'api_service.dart';

/// One published content item (Privacy Policy, Terms & Conditions,
/// Help & Support) from the public v2 API:
/// `{id, title, content, createdAt, updatedAt}`.
class PublishedContent {
  const PublishedContent({
    required this.id,
    required this.title,
    required this.content,
    this.updatedAt,
  });

  final int? id;
  final String title;
  final String content;
  final DateTime? updatedAt;

  factory PublishedContent.fromJson(Map<String, dynamic> json) =>
      PublishedContent(
        id: json['id'] is int
            ? json['id'] as int
            : int.tryParse('${json['id']}'),
        title: (json['title'] ?? '').toString().trim(),
        content: (json['content'] ?? '').toString().trim(),
        updatedAt: DateTime.tryParse(
          (json['updatedAt'] ?? json['createdAt'] ?? '').toString(),
        )?.toLocal(),
      );

  /// A `/legal-documents/{slug}` reply, whose `content` is
  /// `{keyPoints, sections: [{heading, blocks}], footer}`, as plain text.
  /// Empty when there is nothing to read.
  static List<PublishedContent> fromLegalDocument(Object? response) {
    final data = response is Map ? response['data'] ?? response : null;
    final content = data is Map ? data['content'] : null;
    if (data is! Map || content is! Map) return const [];

    List<dynamic> list(Object? value) => value is List ? value : const [];

    /// A block's number and text, with any list items under it.
    String block(Object? value) {
      if (value is! Map) return '${value ?? ''}'.trim();
      return [
        [
          value['num'],
          value['text'],
        ].where((part) => part != null).join(' ').trim(),
        for (final item in list(value['items'])) '• ${block(item)}',
      ].where((line) => line.isNotEmpty).join('\n');
    }

    final text = [
      [for (final point in list(content['keyPoints'])) '• $point'].join('\n'),
      for (final section in list(content['sections']).whereType<Map>())
        [
          '${section['heading'] ?? ''}'.trim(),
          ...list(section['blocks']).map(block),
        ].where((line) => line.isNotEmpty).join('\n'),
      list(content['footer']).join('\n'),
    ].where((part) => part.isNotEmpty).join('\n\n');
    if (text.isEmpty) return const [];
    return [
      PublishedContent(
        id: null,
        title: '${data['title'] ?? ''}'.trim(),
        content: text,
        updatedAt: DateTime.tryParse('${data['effectiveFrom']}'),
      ),
    ];
  }

  /// Documents in `{data: [...]}`, skipping entries without content.
  static List<PublishedContent> listFrom(Object? response) {
    final data = response is Map ? response['data'] : response;
    if (data is! List) return const [];
    return data
        .whereType<Map>()
        .map((e) => PublishedContent.fromJson(Map<String, dynamic>.from(e)))
        .where((d) => d.content.isNotEmpty)
        .toList(growable: false);
  }
}

/// Public content endpoints (no authentication).
class PublishedContentApi {
  PublishedContentApi({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  /// `GET /privacy-policy`: every active policy, in API order.
  Future<List<PublishedContent>> privacyPolicies() async =>
      PublishedContent.listFrom(
        await _apiService.get(ApiEndpoints.privacyPolicy),
      );

  /// `GET /terms-and-conditions`: every active document, in API order.
  Future<List<PublishedContent>> termsAndConditions() async =>
      PublishedContent.listFrom(
        await _apiService.get(ApiEndpoints.termsAndConditions),
      );

  /// `GET /legal-documents/flex-15`: the published Flex 15 terms.
  Future<List<PublishedContent>> flexTerms() async =>
      PublishedContent.fromLegalDocument(
        await _apiService.get(ApiEndpoints.legalDocument('flex-15')),
      );

  /// `GET /legal-documents/{slug}` for one policy. Until the admin publishes
  /// that document (404 today for all but flex-15), the customer Terms of
  /// Use (`GET /terms-and-conditions`) are shown: they carry every policy as
  /// a schedule, so the customer reads the real text instead of "will be
  /// published here soon".
  Future<List<PublishedContent>> legalDocumentOrTerms(String slug) async {
    try {
      final document = PublishedContent.fromLegalDocument(
        await _apiService.get(ApiEndpoints.legalDocument(slug)),
      );
      if (document.isNotEmpty) return document;
    } on ApiException catch (error) {
      if (error.statusCode != 404) rethrow;
    }
    return termsAndConditions();
  }

  /// `GET /help-and-support`: the published support content (the admin
  /// panel keeps at most one item active).
  Future<List<PublishedContent>> helpAndSupport() async =>
      PublishedContent.listFrom(
        await _apiService.get(ApiEndpoints.helpAndSupport),
      );
}
