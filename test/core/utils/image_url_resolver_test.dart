import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/utils/image_url_resolver.dart';

void main() {
  test('resolves backend image keys against the shared S3 base URL', () {
    expect(
      ImageUrlResolver.resolve('drivers/avatar-1.png'),
      '${ApiEndpoints.imageBaseUrl}drivers/avatar-1.png',
    );
    expect(
      ImageUrlResolver.resolve('/uploads/proof/photo.jpg'),
      '${ApiEndpoints.imageBaseUrl}uploads/proof/photo.jpg',
    );
  });

  test('preserves complete URLs and safely handles empty values', () {
    const completeUrl = 'https://example.com/image.png?size=large';
    expect(ImageUrlResolver.resolve(completeUrl), completeUrl);
    expect(ImageUrlResolver.resolve(null), isEmpty);
    expect(ImageUrlResolver.resolve('  '), isEmpty);
  });

  test('resolves API media paths against the API origin, not S3', () {
    expect(
      ImageUrlResolver.resolve('/api/v2/trips/4/driver-image'),
      'https://api.movezo.in/api/v2/trips/4/driver-image',
    );
  });
}
