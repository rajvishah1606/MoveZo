import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/core/services/shared_preferences.dart';
import 'package:movezo/features/home/model/vehicle_banner.dart';
import 'package:movezo/features/home/provider/vehicle_banner_provider.dart';
import 'package:movezo/features/home/widgets/home_banner_image.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:shimmer/shimmer.dart';

void main() {
  test('banners keep the API order and skip unusable ones', () {
    final banners = VehicleBanner.listFromResponse({
      'data': [
        {'id': 1, 'imageUrl': 'banners/summer.png', 'type': 'promo'},
        {'id': 2, 'imageUrl': 'https://cdn.x/off.png', 'type': 'DISCOUNT'},
        {'id': 3, 'image': 'banners/old.png', 'isActive': false},
        {'id': 4, 'title': 'No image'},
      ],
    });

    expect(banners.map((banner) => banner.id), ['1', '2']);
    expect(
      banners.first.imageUrl,
      '${ApiEndpoints.imageBaseUrl}banners/summer.png',
    );
    expect(banners.last.imageUrl, 'https://cdn.x/off.png');
    expect(banners.last.isDiscount, isTrue);
  });

  test('nested banner lists parse in order', () {
    final banners = VehicleBanner.listFromResponse({
      'data': {
        'banners': [
          {'id': 'a', 'imageUrl': 'a.png', 'sortOrder': 1},
          {'id': 'b', 'imageUrl': 'b.png', 'discountPercent': '20'},
        ],
      },
    });

    expect(banners.map((banner) => banner.id), ['a', 'b']);
  });

  test('banner1Url fills the top banner and banner2Url the lower one', () {
    final banners = VehicleBanner.listFromResponse({
      'status': true,
      'statusCode': 200,
      'data': {
        'banners': [
          {
            'id': '1414f518-a2e7-49c0-ab6c-88c42ee29460',
            'banner1Url': 'vehicle-banners/banner-1/top.png',
            'banner2Url': 'vehicle-banners/banner-2/lower.png',
            'isActive': true,
            'deletedAt': null,
          },
        ],
      },
      'meta': {'total': 1, 'page': 1, 'limit': 20, 'pageCount': 1},
    });

    expect(banners.map((banner) => banner.imageUrl), [
      '${ApiEndpoints.imageBaseUrl}vehicle-banners/banner-1/top.png',
      '${ApiEndpoints.imageBaseUrl}vehicle-banners/banner-2/lower.png',
    ]);
  });

  test('banner endpoint asks for page 1 with 20 items', () {
    expect(
      ApiEndpoints.vehicleBannersPage(),
      'https://api.movezo.in/api/v2/vehicle-banners?page=1&limit=20',
    );
  });

  test('first API banner is the first Home banner; kept on failure', () async {
    SharedPreferences.setMockInitialValues({
      AppPreferences.accessTokenKey: 'token',
    });
    var fail = false;
    final provider = VehicleBannerProvider(
      apiService: ApiService(
        client: MockClient((request) async {
          expect(request.url.toString(), ApiEndpoints.vehicleBannersPage());
          if (fail) return http.Response('{"message":"down"}', 500);
          return http.Response(
            jsonEncode({
              'data': [
                {'id': 7, 'imageUrl': 'other.png'},
                {'id': 8, 'imageUrl': 'off.png', 'type': 'discount'},
              ],
            }),
            200,
          );
        }),
      ),
    );
    addTearDown(provider.dispose);

    expect(provider.hasLoaded, isFalse);
    await provider.loadBanners();
    expect(provider.hasLoaded, isTrue);
    expect(provider.primaryBanner?.id, '7');
    expect(provider.secondaryBanner?.id, '8');

    fail = true;
    await provider.loadBanners();
    expect(provider.primaryBanner?.id, '7');
    expect(provider.isLoading, isFalse);
  });

  testWidgets('banner shows a placeholder while loading, then hides', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(home: HomeBannerImage(banner: null, isLoading: true)),
    );
    expect(find.byType(Shimmer), findsOneWidget);
    expect(find.byType(Image), findsNothing);

    await tester.pumpWidget(
      const MaterialApp(home: HomeBannerImage(banner: null, isLoading: false)),
    );
    expect(find.byType(Shimmer), findsNothing);
    expect(find.byType(Image), findsNothing);
  });
}
