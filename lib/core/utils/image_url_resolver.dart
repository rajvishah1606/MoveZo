import '../constants/api_endpoints.dart';

class ImageUrlResolver {
  const ImageUrlResolver._();

  /// Converts backend image keys/relative paths into public S3 URLs.
  /// Fully-qualified URLs are preserved for backward-compatible mock data.
  static String resolve(String? value) {
    final path = value?.trim() ?? '';
    if (path.isEmpty) return '';

    final uri = Uri.tryParse(path);
    if (uri != null && uri.hasScheme) return path;

    // Trip/driver media routes are API paths, not S3 object keys.
    if (path.startsWith('/api/')) {
      final apiOrigin = Uri.parse(ApiEndpoints.baseUrl).origin;
      return '$apiOrigin$path';
    }

    final relativePath = path.replaceFirst(RegExp(r'^/+'), '');
    return '${ApiEndpoints.imageBaseUrl}$relativePath';
  }
}
