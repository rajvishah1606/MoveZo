import 'trip_stop.dart';

class EpodBundle {
  const EpodBundle({
    required this.mediaUrls,
    this.tripId,
    this.deliveryOtp,
    this.otpVerified = false,
    this.deliveryAddress,
    this.stopAddresses = const [],
    this.latitude,
    this.longitude,
    this.capturedAt,
    this.receiverName,
    this.receiverPhone,
    this.signatureUrl,
    this.invoiceNumber,
    this.invoiceDate,
    this.totalAmount,
    this.currency = 'INR',
    this.ewayGenerated = false,
  });

  final int? tripId;
  final List<String> mediaUrls;
  final String? deliveryOtp;
  final bool otpVerified;
  final String? deliveryAddress;

  /// Ordered intermediate stop addresses before the final delivery.
  final List<String> stopAddresses;
  final double? latitude;
  final double? longitude;
  final DateTime? capturedAt;
  final String? receiverName;
  final String? receiverPhone;
  final String? signatureUrl;
  final String? invoiceNumber;
  final DateTime? invoiceDate;
  final num? totalAmount;
  final String currency;
  final bool ewayGenerated;

  bool get hasInvoiceData =>
      invoiceNumber?.trim().isNotEmpty == true ||
      invoiceDate != null ||
      totalAmount != null ||
      ewayGenerated;

  /// The delivery OTP digits in an ePOD or trip payload, or null. A code
  /// object (`{otp, verifiedAt, …}`) gives only its code, so no other details
  /// reach the Delivery OTP row.
  static String? otpFrom(Map<String, dynamic> data) {
    final delivery = _asMap(data['delivery']);
    final epod = _asMap(data['epod']);
    final trip = _asMap(data['trip']);
    for (final value in [
      data['deliveryOtp'],
      data['deliveryOTP'],
      data['receiverOtp'],
      data['dropOtp'],
      delivery['otp'],
      epod['deliveryOtp'],
      epod['otp'],
      data['otp'],
      trip['deliveryOtp'],
    ]) {
      final digits = _otpDigits(value);
      if (digits != null) return digits;
    }
    return null;
  }

  factory EpodBundle.fromResponse(dynamic response) {
    final root = _asMap(response);
    final data = _asMap(root['data']).isNotEmpty ? _asMap(root['data']) : root;
    final epod = _firstMap([
      data['epod'],
      data['ePod'],
      data['proofOfDelivery'],
      data['proof'],
      data,
    ]);
    final location = _firstMap([
      epod['location'],
      epod['gps'],
      data['deliveryLocation'],
    ]);
    final receiver = _firstMap([epod['receiver'], data['receiver']]);
    final route = _firstMap([
      epod['route'],
      data['route'],
      _asMap(data['trip'])['route'],
    ]);
    final invoice = _firstMap([
      data['invoice'],
      data['gstInvoice'],
      epod['invoice'],
      epod['gstInvoice'],
      data,
    ]);

    final rawMedia = _firstValue([
      epod['files'],
      epod['media'],
      epod['mediaUrls'],
      epod['photos'],
      epod['proofImages'],
      data['files'],
    ]);

    return EpodBundle(
      tripId: _asInt(_firstValue([epod['tripId'], data['tripId']])),
      mediaUrls: _mediaUrls(rawMedia),
      deliveryOtp: otpFrom(epod) ?? otpFrom(data),
      otpVerified:
          _asBool(
            _firstValue([
              epod['otpVerified'],
              epod['deliveryOtpVerified'],
              data['otpVerified'],
              _asMap(epod['deliveryOtp'])['verified'],
              _asMap(epod['otp'])['verified'],
            ]),
          ) ||
          _firstValue([
                epod['deliveryOtpVerifiedAt'],
                data['deliveryOtpVerifiedAt'],
                _asMap(epod['deliveryOtp'])['verifiedAt'],
                _asMap(epod['otp'])['verifiedAt'],
              ]) !=
              null,
      deliveryAddress: _asString(
        _firstValue([
          location['address'],
          epod['deliveryAddress'],
          data['deliveryAddress'],
        ]),
      ),
      stopAddresses: _stopAddresses(
        _firstValue([route['stops'], epod['stops'], data['stops']]),
      ),
      latitude: _asDouble(
        _firstValue([location['latitude'], location['lat'], epod['latitude']]),
      ),
      longitude: _asDouble(
        _firstValue([
          location['longitude'],
          location['lng'],
          epod['longitude'],
        ]),
      ),
      capturedAt: _asDate(
        _firstValue([
          epod['capturedAt'],
          epod['deliveredAt'],
          epod['completedAt'],
          data['capturedAt'],
        ]),
      ),
      receiverName: _asString(
        _firstValue([
          receiver['name'],
          receiver['fullName'],
          epod['receiverName'],
        ]),
      ),
      receiverPhone: _asString(
        _firstValue([
          receiver['phone'],
          receiver['mobile'],
          epod['receiverPhone'],
        ]),
      ),
      signatureUrl: _mediaUrl(
        _firstValue([
          epod['signatureUrl'],
          epod['receiverSignatureUrl'],
          epod['signature'],
          epod['receiverSignature'],
          data['signatureUrl'],
          data['receiverSignatureUrl'],
          data['receiverSignature'],
        ]),
      ),
      invoiceNumber: _asString(
        _firstValue([
          invoice['invoiceNumber'],
          invoice['invoiceNo'],
          invoice['gstInvoiceNumber'],
          invoice['number'],
        ]),
      ),
      invoiceDate: _asDate(
        _firstValue([
          invoice['invoiceDate'],
          invoice['issuedAt'],
          invoice['issuedOn'],
          invoice['createdAt'],
        ]),
      ),
      totalAmount: _rupees(invoice, data),
      currency:
          _asString(_firstValue([invoice['currency'], data['currency']])) ??
          'INR',
      ewayGenerated: _asGenerated(
        _firstValue([
          invoice['ewayGenerated'],
          invoice['eWayGenerated'],
          invoice['ewayBillNumber'],
          invoice['eWayBillNumber'],
          invoice['ewayBill'],
          invoice['eWayBill'],
        ]),
      ),
    );
  }
}

Map<String, dynamic> _asMap(dynamic value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  return const {};
}

Map<String, dynamic> _firstMap(List<dynamic> values) {
  for (final value in values) {
    final map = _asMap(value);
    if (map.isNotEmpty) return map;
  }
  return const {};
}

dynamic _firstValue(List<dynamic> values) {
  for (final value in values) {
    if (value == null) continue;
    if (value is String && value.trim().isEmpty) continue;
    return value;
  }
  return null;
}

String? _asString(dynamic value) {
  if (value == null) return null;
  if (value is Map) return _mediaUrl(value);
  final text = value.toString().trim();
  return text.isEmpty ? null : text;
}

String? _otpDigits(dynamic value) {
  if (value is Map) {
    final map = _asMap(value);
    // `pickup` is deliberately absent: only the drop code belongs here.
    for (final key in const [
      'deliveryOtp',
      'delivery',
      'drop',
      'otp',
      'code',
      'value',
    ]) {
      final digits = _otpDigits(map[key]);
      if (digits != null) return digits;
    }
    return null;
  }
  if (value is! String && value is! int) return null;
  final text = value.toString().replaceAll(RegExp(r'[\s-]'), '');
  return RegExp(r'^\d{4,6}$').hasMatch(text) ? text : null;
}

int? _asInt(dynamic value) =>
    value is num ? value.toInt() : int.tryParse(value?.toString() ?? '');

double? _asDouble(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse(value?.toString() ?? '');

/// The invoice total in rupees. The ePOD invoice sends its amount in paise
/// (₹145 arrives as 14500), so explicit `…Paise` keys and the plain amount
/// keys are divided by 100; `totalFare` follows the trip API and is already
/// in rupees.
num? _rupees(Map<String, dynamic> invoice, Map<String, dynamic> data) {
  for (final value in [
    invoice['totalAmountPaise'],
    invoice['amountPaise'],
    invoice['totalPaise'],
    invoice['grandTotalPaise'],
    invoice['totalAmount'],
    invoice['amount'],
    invoice['total'],
    invoice['grandTotal'],
    data['totalAmountPaise'],
    data['totalAmount'],
  ]) {
    final paise = _asNum(value);
    if (paise != null) return paise / 100;
  }
  return _asNum(invoice['totalFare']);
}

num? _asNum(dynamic value) =>
    value is num ? value : num.tryParse(value?.toString() ?? '');

bool _asBool(dynamic value) {
  if (value is bool) return value;
  if (value is num) return value != 0;
  final text = value?.toString().toLowerCase();
  return text == 'true' || text == 'yes' || text == 'verified' || text == '1';
}

bool _asGenerated(dynamic value) {
  if (value is bool || value is num) return _asBool(value);
  final text = value?.toString().trim().toLowerCase();
  return text != null && text.isNotEmpty && text != 'false' && text != '0';
}

DateTime? _asDate(dynamic value) =>
    value == null ? null : DateTime.tryParse(value.toString())?.toLocal();

List<String> _stopAddresses(dynamic value) => value is List
    ? [
        for (final stop in value)
          ?_asString(
            stop is Map
                ? _firstValue([
                    flatStop(stop)['address'],
                    flatStop(stop)['formattedAddress'],
                    flatStop(stop)['name'],
                  ])
                : stop,
          ),
      ]
    : const [];

List<String> _mediaUrls(dynamic value) {
  final values = value is List ? value : (value == null ? const [] : [value]);
  return values.map(_mediaUrl).whereType<String>().toSet().toList();
}

String? _mediaUrl(dynamic value) {
  if (value == null) return null;
  if (value is Map) {
    final map = _asMap(value);
    return _asString(
      _firstValue([
        map['url'],
        map['fileUrl'],
        map['mediaUrl'],
        map['imageUrl'],
        map['signatureUrl'],
        map['downloadUrl'],
        map['path'],
        map['key'],
      ]),
    );
  }
  return _asString(value);
}
