import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:movezo/core/constants/api_endpoints.dart';
import 'package:movezo/core/services/api_service.dart';
import 'package:movezo/features/livetracking/model/epod_bundle.dart';
import 'package:movezo/features/livetracking/provider/epod_invoice_provider.dart';

class _FakeEpodApiService extends ApiService {
  String? requestedUrl;
  bool? requestedAuth;

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    requestedUrl = url;
    requestedAuth = requiresAuth;
    return {
      'status': true,
      'data': {
        'epodSubmitted': true,
        'epod': {
          'tripId': 42,
          'files': [
            {'url': 'delivery/photo-1.jpg'},
          ],
          'deliveryOtp': '2468',
          'deliveryOtpVerifiedAt': '2026-09-05T10:00:00.000Z',
          'location': {
            'address': 'Vatva, Ahmedabad',
            'latitude': 22.96,
            'longitude': 72.62,
          },
          'capturedAt': '2026-09-05T10:05:00.000Z',
          'receiverName': 'Kunal Mehta',
          'receiverPhone': '+919876543210',
          'signatureUrl': 'delivery/signature.png',
        },
        'invoice': {
          'invoiceNumber': 'INV-42',
          'invoiceDate': '2026-09-05T10:06:00.000Z',
          'totalAmount': 142000, // paise
          'currency': 'INR',
          'ewayGenerated': true,
        },
      },
    };
  }

  @override
  Future<Uint8List> getBytes(
    String url, {
    bool requiresAuth = false,
    String accept = 'application/pdf',
  }) async {
    requestedUrl = url;
    requestedAuth = requiresAuth;
    return Uint8List.fromList([0x25, 0x50, 0x44, 0x46]);
  }
}

class _NotSubmittedEpodApiService extends ApiService {
  final requestedUrls = <String>[];

  @override
  Future<dynamic> get(String url, {bool requiresAuth = false}) async {
    requestedUrls.add(url);
    return {
      'status': true,
      'statusCode': 200,
      'data': {
        'tripId': 1,
        'status': 'pending',
        'epodSubmitted': false,
        'tripStatus': 'at_pickup',
      },
      'meta': {'ePodPending': true},
    };
  }
}

void main() {
  test('parses nested ePOD and invoice data without static screen values', () {
    final bundle = EpodBundle.fromResponse({
      'data': {
        'epod': {
          'tripId': '42',
          'mediaUrls': ['proof.jpg'],
          'deliveryOtp': '2468',
          'otpVerified': true,
          'gps': {'lat': 22.96, 'lng': 72.62},
          'receiver': {'fullName': 'Kunal', 'mobile': '9876543210'},
        },
        'gstInvoice': {
          'invoiceNo': 'INV-42',
          // The ePOD invoice sends paise.
          'amount': 142000,
          'currency': 'INR',
        },
      },
    });

    expect(bundle.tripId, 42);
    expect(bundle.mediaUrls, ['proof.jpg']);
    expect(bundle.deliveryOtp, '2468');
    expect(bundle.otpVerified, isTrue);
    expect(bundle.latitude, 22.96);
    expect(bundle.longitude, 72.62);
    expect(bundle.receiverName, 'Kunal');
    expect(bundle.receiverPhone, '9876543210');
    expect(bundle.invoiceNumber, 'INV-42');
    expect(bundle.totalAmount, 1420);
    expect(bundle.hasInvoiceData, isTrue);
  });

  test('maps receiver signature image objects and flat GST invoice fields', () {
    final bundle = EpodBundle.fromResponse({
      'data': {
        'tripId': 5,
        'epodSubmitted': true,
        'receiverSignature': {'imageUrl': '/api/v2/trips/5/receiver-signature'},
        'gstInvoiceNumber': 'GST-INV-5',
        'invoiceDate': '2026-10-11T10:30:00.000Z',
        'grandTotal': 165000, // paise
        'currency': 'INR',
        'eWayBillNumber': 'EWAY-5',
      },
    });

    expect(bundle.signatureUrl, '/api/v2/trips/5/receiver-signature');
    expect(bundle.invoiceNumber, 'GST-INV-5');
    expect(bundle.invoiceDate, isNotNull);
    expect(bundle.totalAmount, 1650);
    expect(bundle.ewayGenerated, isTrue);
    expect(bundle.hasInvoiceData, isTrue);
  });

  test('parses ordered route stops from the ePOD response', () {
    final bundle = EpodBundle.fromResponse({
      'data': {
        'tripId': 81,
        'route': {
          'stops': [
            {'address': 'Stop One'},
            'Stop Two',
            {'lat': 23},
          ],
        },
        'epod': {
          'location': {'address': 'Final Drop'},
        },
      },
    });

    expect(bundle.stopAddresses, ['Stop One', 'Stop Two']);
    expect(bundle.deliveryAddress, 'Final Drop');
  });

  test('does not claim GST invoice data when API omits the invoice', () {
    final bundle = EpodBundle.fromResponse({
      'data': {'tripId': 5, 'epodSubmitted': true},
    });

    expect(bundle.hasInvoiceData, isFalse);
  });

  test('loads the authenticated trip ePOD endpoint', () async {
    final api = _FakeEpodApiService();
    final provider = EpodInvoiceProvider(apiService: api);
    addTearDown(provider.dispose);

    expect(await provider.load(42), isTrue);
    expect(api.requestedUrl, ApiEndpoints.tripEpod(42));
    expect(api.requestedAuth, isTrue);
    expect(provider.bundle?.invoiceNumber, 'INV-42');
    expect(provider.bundle?.mediaUrls, ['delivery/photo-1.jpg']);
    expect(provider.isSubmitted, isTrue);
    expect(provider.isPending, isFalse);
  });

  test(
    'blocks an unsubmitted ePOD response without creating an empty bundle',
    () async {
      final api = _NotSubmittedEpodApiService();
      final provider = EpodInvoiceProvider(apiService: api);
      addTearDown(provider.dispose);

      expect(await provider.load(1), isFalse);
      expect(api.requestedUrls, [ApiEndpoints.tripEpod(1)]);
      expect(provider.isPending, isTrue);
      expect(provider.errorMessage, isNull);
      expect(provider.bundle, isNull);
    },
  );

  test('downloads the authenticated ePOD PDF endpoint', () async {
    final api = _FakeEpodApiService();
    final provider = EpodInvoiceProvider(apiService: api);
    addTearDown(provider.dispose);

    final bytes = await provider.downloadPdf(42);

    expect(api.requestedUrl, ApiEndpoints.tripEpodPdf(42));
    expect(api.requestedAuth, isTrue);
    expect(bytes, Uint8List.fromList([0x25, 0x50, 0x44, 0x46]));
  });
}
