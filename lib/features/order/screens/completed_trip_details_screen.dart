import 'package:easy_localization/easy_localization.dart';
import '../../../core/constants/common_font.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/services/vehicle_image_cache.dart';
import '../../../core/utils/image_url_resolver.dart';
import '../../../core/utils/name_format.dart';
import '../../../core/widgets/vehicle_image.dart';
import '../../../routes/app_navigator.dart';
import '../../livetracking/screens/epod_invoice_screen.dart';
import '../../livetracking/provider/epod_invoice_provider.dart';
import '../../../core/widgets/movezo_dashed_line.dart';
import '../../livetracking/model/trip_stop.dart';
import '../model/trip_fare.dart';
import '../model/trip_times.dart';
import '../provider/orders_provider.dart';
import '../rebook/book_again_button.dart';
import '../rebook/booking_memory.dart';
import '../services/invoice_download.dart';
import '../../../core/widgets/route_point_marker.dart';
import 'package:movezo/core/utils/vehicle_category.dart';
import '../../../core/utlis/delivery_slot.dart';

class CompletedTripDetailsScreen extends StatefulWidget {
  const CompletedTripDetailsScreen({
    required this.order,
    this.details,
    this.downloadInvoice = downloadTripInvoice,
    super.key,
  });

  final ShipmentOrder order;
  final Map<String, dynamic>? details;

  /// Overridable for tests.
  final Future<void> Function(
    BuildContext context, {
    required int? tripId,
    ShipmentOrder? fallbackOrder,
    Map<String, dynamic>? fallbackDetails,
  })
  downloadInvoice;

  @override
  State<CompletedTripDetailsScreen> createState() =>
      _CompletedTripDetailsScreenState();
}

const Color _muted = Color(0xFF8A8A8A);

class _CompletedTripDetailsScreenState
    extends State<CompletedTripDetailsScreen> {
  int _rating = 0;

  /// A cancelled trip has no ePOD, invoice or completion.
  bool get _isCancelled => widget.order.status == OrderStatus.cancelled;
  bool _isCheckingEpod = false;

  Future<void> _openEpod() async {
    final tripId = widget.order.tripId;
    if (tripId == null || _isCheckingEpod) return;
    setState(() => _isCheckingEpod = true);
    final provider = EpodInvoiceProvider();
    final ready = await provider.load(tripId);
    final pending = provider.isPending;
    final error = provider.errorMessage;
    provider.dispose();
    if (!mounted) return;
    setState(() => _isCheckingEpod = false);
    if (!ready) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            pending
                ? 'epod_not_submitted'.tr()
                : error ?? 'epod_load_failed'.tr(),
          ),
        ),
      );
      return;
    }
    AppNavigator.pushRoute(
      context,
      MaterialPageRoute(builder: (_) => EpodInvoiceScreen(tripId: tripId)),
    );
  }

  @override
  void initState() {
    super.initState();
    // Remembered pricing-estimate artwork, keyed by vehicle class.
    VehicleImageCache.ensureLoaded().then((_) {
      if (mounted) setState(() {});
    });
    _loadBookedStops();
  }

  /// The stops as booked on this phone, for receivers the trip API omits.
  List<dynamic> _bookedStops = const [];

  Future<void> _loadBookedStops() async {
    final load = _root['load'];
    final loadId = _root['loadId'] ?? (load is Map ? load['id'] : null);
    if (loadId == null) return;
    final booking = await BookingMemory.byLoadId({'$loadId'});
    final stops = booking?['stops'];
    if (mounted && stops is List) setState(() => _bookedStops = stops);
  }

  /// [stop] with the booked receiver name / phone wherever the trip API sent
  /// none.
  Map<String, dynamic> _withBookedReceiver(
    int index,
    Map<String, dynamic> stop,
  ) {
    // Only when both list the same stops, so a receiver never moves stops.
    if (_bookedStops.length != _stops.length) return stop;
    final booked = _map(_bookedStops[index]);
    final contact = _firstMap([stop['contact'], stop['receiver']]);
    bool has(List<dynamic> values) => _text(values, fallback: '').isNotEmpty;
    return {
      ...stop,
      if (!has([
        stop['contactName'],
        stop['receiverName'],
        contact['fullName'],
        contact['name'],
      ]))
        'receiverName': booked['contactName'] ?? booked['receiverName'],
      if (!has([
        stop['contactPhone'],
        stop['contactNumber'],
        stop['receiverPhone'],
        contact['phone'],
        contact['phoneNumber'],
      ]))
        'receiverPhone': booked['contactNumber'] ?? booked['receiverPhone'],
    };
  }

  /// Trip API image when the backend sends one, else the artwork remembered
  /// from pricing estimates / Home Shifting options for the same class.
  String get _vehicleImageUrl {
    final direct = _text([
      _vehicle['imageUrl'],
      _vehicle['image'],
      _root['vehicleImageUrl'],
    ], fallback: '');
    if (direct.isNotEmpty) return ImageUrlResolver.resolve(direct);
    return VehicleImageCache.urlFor(
      _text([_vehicle['vehicleClass'], _root['vehicleClass']], fallback: ''),
    );
  }

  bool _isDownloadingInvoice = false;

  /// The same invoice and View / Share choices as the ePOD screen.
  Future<void> _downloadInvoice() async {
    if (_isDownloadingInvoice) return;
    setState(() => _isDownloadingInvoice = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.downloadInvoice(
        context,
        tripId: widget.order.tripId,
        fallbackOrder: widget.order,
        fallbackDetails: widget.details ?? widget.order.raw,
      );
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text('invoice_download_failed'.tr())),
      );
    } finally {
      if (mounted) setState(() => _isDownloadingInvoice = false);
    }
  }

  Map<String, dynamic> get _root {
    final source = widget.details ?? widget.order.raw;
    for (final key in const ['trip', 'data', 'result', 'order']) {
      final nested = _map(source[key]);
      if (nested.isNotEmpty) return nested;
    }
    return source;
  }

  Map<String, dynamic> get _driver => _firstMap([
    _root['driver'],
    _root['assignedDriver'],
    _root['driverDetails'],
  ]);

  Map<String, dynamic> get _vehicle => _firstMap([
    _root['vehicle'],
    _root['assignedVehicle'],
    _root['vehicleDetails'],
  ]);

  Map<String, dynamic> get _route =>
      _firstMap([_root['route'], _root['routeDetails']]);

  Map<String, dynamic> get _pricing {
    final pricing = TripFare.pricingOf(_root);
    return pricing.isNotEmpty ? pricing : _map(_root['payment']);
  }

  TripFare get _fare => TripFare.fromTrip(_root);

  Map<String, dynamic> get _pickup =>
      _firstMap([_route['pickup'], _root['pickup'], _root['pickupLocation']]);

  Map<String, dynamic> get _drop => _firstMap([
    _route['drop'],
    _route['dropoff'],
    _root['drop'],
    _root['dropoff'],
    _root['dropLocation'],
  ]);

  /// Ordered intermediate stops; plain-string stops become `{address}` maps.
  List<Map<String, dynamic>> get _stops {
    final stops = _route['stops'] ?? _root['stops'];
    if (stops is! List) return const [];
    return [
      for (final stop in stops)
        // The trip API nests the place under `location`.
        if (stop is Map)
          flatStop(stop)
        else if ((stop?.toString().trim() ?? '').isNotEmpty)
          {'address': stop.toString().trim()},
    ];
  }

  String _text(List<dynamic> values, {String fallback = '--'}) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty) return text;
    }
    return fallback;
  }

  double? _number(List<dynamic> values) {
    for (final value in values) {
      if (value is num) return value.toDouble();
      final parsed = double.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return null;
  }

  String _money(double? value) {
    if (value == null) return '--';
    final amount = value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(2);
    return '₹ $amount';
  }

  @override
  Widget build(BuildContext context) {
    final vehicleLabel = _text([
      _vehicle['displayName'],
      vehicleCategoryLabel(_vehicle['vehicleClass']?.toString()),
      vehicleCategoryLabel(_vehicle['type']?.toString()),
      widget.order.vehicleInfoKey,
    ]);
    final vehicleImageUrl = _vehicleImageUrl;
    final registration = _text([
      _vehicle['registrationNumber'],
      _vehicle['registrationNo'],
      _vehicle['numberPlate'],
    ], fallback: '');
    final driverName = capitalizeName(
      _text([_driver['fullName'], _driver['name'], widget.order.driverName]),
    );
    final fare = _fare;
    final times = TripTimes.fromTrip(_root);
    final total = _number([
      fare.total,
      _root['totalAmount'],
      _root['amount'],
      _pricing['totalAmount'],
      _pricing['total'],
      widget.order.price?.replaceAll(RegExp(r'[^0-9.]'), ''),
    ]);

    return Scaffold(
      key: const ValueKey('completed-trip-details-screen'),
      backgroundColor: const Color(0xFFF3F6FA),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          onPressed: () => AppNavigator.pop(context),
          icon: const Icon(Icons.arrow_back),
        ),
        title: Text(
          'trip_details'.tr(),
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            fontFamily: Fonts.helveticaBold,
            color: colorregulartext,
          ),
        ),
        actions: [
          if (widget.order.tripId != null && !_isCancelled)
            IconButton(
              key: const ValueKey('completed-trip-epod'),
              tooltip: 'epod_view'.tr(),
              onPressed: _isCheckingEpod ? null : _openEpod,
              icon: _isCheckingEpod
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.assignment_turned_in_outlined),
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 110),
        children: [
          Container(
            color: Colors.white,
            padding: const EdgeInsets.fromLTRB(
              MovezoLayout.pageHorizontalPadding,
              12,
              MovezoLayout.pageHorizontalPadding,
              16,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (widget.order.id.isNotEmpty) ...[
                        Text(
                          widget.order.id,
                          style: TextStyle(
                            color: colorregulartext,
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            fontFamily: Fonts.helveticaBold,
                          ),
                        ),
                        const SizedBox(height: 4),
                      ],
                      Text(
                        widget.order.timestamp,
                        style: const TextStyle(
                          fontSize: Fonts.sizeRegular,
                          color: _muted,
                          fontFamily: Fonts.helveticaRegular,
                        ),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: _isCancelled
                            ? const Color(0xFFFDE8E8)
                            : const Color(0xFFDDF8E8),
                        borderRadius: BorderRadius.circular(7),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            _isCancelled ? Icons.cancel : Icons.check_circle,
                            size: 14,
                            color: _isCancelled
                                ? const Color(0xFFD32F2F)
                                : const Color(0xFF168451),
                          ),
                          const SizedBox(width: 5),
                          Text(
                            _isCancelled
                                ? 'cancelled'.tr()
                                : 'badge_completed'.tr(),
                            style: TextStyle(
                              color: _isCancelled
                                  ? const Color(0xFFD32F2F)
                                  : const Color(0xFF168451),
                              fontSize: Fonts.sizeBold,
                              fontWeight: FontWeight.w700,
                              fontFamily: Fonts.helveticaBold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: MovezoLayout.pageHorizontalPadding,
            ),
            child: _card(
              Column(
                children: [
                  Row(
                    children: [
                      // API vehicle artwork only — no generic icon. Hidden
                      // until an image for this vehicle class is known.
                      if (vehicleImageUrl.isNotEmpty) ...[
                        SizedBox(
                          key: const ValueKey('completed-trip-vehicle-image'),
                          height: 48,
                          width: 72,
                          child: VehicleImage(
                            imageUrl: vehicleImageUrl,
                            semanticLabel: vehicleLabel,
                          ),
                        ),
                        const SizedBox(width: 12),
                      ],
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              registration.isEmpty
                                  ? vehicleLabel
                                  : '$vehicleLabel · $registration',
                              style: TextStyle(
                                color: colorregulartext,
                                fontWeight: FontWeight.w700,
                                fontSize: Fonts.sizeBold,
                                fontFamily: Fonts.helveticaBold,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              driverName,
                              style: const TextStyle(
                                color: _muted,
                                fontSize: Fonts.sizeRegular,
                                fontFamily: Fonts.helveticaRegular,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  // Container(
                  //   width: double.infinity,
                  //   padding: const EdgeInsets.symmetric(vertical: 12),
                  //   decoration: BoxDecoration(
                  //     color: const Color(0xFFF6F8FB),
                  //     borderRadius: BorderRadius.circular(12),
                  //   ),
                  //   child: Column(
                  //     children: [
                  //       Text('rate_your_driver'.tr()),
                  //       const SizedBox(height: 10),
                  //       Row(
                  //         mainAxisAlignment: MainAxisAlignment.center,
                  //         children: List.generate(
                  //           5,
                  //           (index) => IconButton(
                  //             onPressed: () =>
                  //                 setState(() => _rating = index + 1),
                  //             icon: Icon(
                  //               index < _rating
                  //                   ? Icons.star
                  //                   : Icons.star_border,
                  //               color: const Color(0xFF075BE8),
                  //               size: 34,
                  //             ),
                  //           ),
                  //         ),
                  //       ),
                  //     ],
                  //   ),
                  // ),
                  // const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF6F8FB),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      children: [
                        _locationRow(
                          pickup: true,
                          connectBelow: true,
                          time: times.pickup,
                          timeLabelKey: times.pickupLabelKey,
                          contact: _contact(_pickup, side: 'pickup'),
                          address: _address(
                            _pickup,
                            widget.order.pickupLocationKey,
                          ),
                        ),
                        for (final (index, stop) in _stops.indexed) ...[
                          _locationRow(
                            pickup: false,
                            connectBelow: true,
                            stopNumber: index + 1,
                            contact: _contact(
                              _withBookedReceiver(index, stop),
                              // "Stop 1 · Pickup" when the trip says what
                              // happens there.
                              fallback: [
                                '${'stop'.tr()} ${index + 1}',
                                if (const {
                                  'pickup',
                                  'drop',
                                }.contains('${stop['action']}'))
                                  'stop_action_${stop['action']}'.tr(),
                              ].join(' · '),
                            ),
                            address: _address(stop, ''),
                            time: DateTime.tryParse(
                              '${stop['completedAt'] ?? ''}',
                            )?.toLocal(),
                            timeLabelKey: 'stop_completed_label',
                          ),
                        ],
                        _locationRow(
                          pickup: false,
                          time: times.drop,
                          timeLabelKey: times.dropLabelKey,
                          contact: _contact(_drop, side: 'drop'),
                          address: _address(
                            _drop,
                            widget.order.dropoffLocationKey,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: MovezoLayout.pageHorizontalPadding,
            ),
            child: _card(
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.start,
                children: [
                  Text(
                    'fare_details'.tr(),
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      fontFamily: Fonts.helveticaBold,
                      color: colorregulartext,
                    ),
                  ),
                  const SizedBox(height: 16),
                  _fareRow(
                    'order_details_trip_fare'.tr(),
                    fare.tripFareForRows ?? (fare.hasAny ? null : total),
                  ),
                  if (fare.hasCoupon)
                    _fareRow(
                      fare.couponRowLabel(
                            (code) =>
                                'coupon_row'.tr(namedArgs: {'code': code}),
                          ) ??
                          'coupon_row_plain'.tr(),
                      -fare.couponAmount!,
                    ),
                  if (fare.movezoFee != null)
                    _fareRow('order_details_movezo_fee'.tr(), fare.movezoFee),
                  _fareRow(
                    'order_details_fare_without_tax'.tr(),
                    fare.fareWithoutTax ?? (fare.hasAny ? null : total),
                  ),
                  _fareRow(
                    fare.taxRatePercent == null
                        ? (fare.taxType ?? 'order_details_tax'.tr())
                        : '${fare.taxType ?? 'order_details_tax'.tr()} '
                              '(${_plain(fare.taxRatePercent!)}%)',
                    fare.taxAmount,
                  ),
                  for (final (label, value) in [
                    ('CGST', fare.cgst),
                    ('SGST', fare.sgst),
                    ('IGST', fare.igst),
                  ])
                    if (value != null && value > 0) _fareRow(label, value),
                  if (_number([
                        _pricing['krishiKalyanCess'],
                        _pricing['cess'],
                      ]) !=
                      null)
                    _fareRow(
                      'Krishi Kalyan Cess',
                      _number([_pricing['krishiKalyanCess'], _pricing['cess']]),
                    ),
                  const Divider(height: 24),
                  _fareRow('total_fare'.tr(), total, bold: true),
                  if (fare.isEstimated)
                    Text(
                      'order_details_fare_estimated'.tr(),
                      style: const TextStyle(
                        fontSize: Fonts.sizeRegular,
                        color: _muted,
                        fontFamily: Fonts.helveticaRegular,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            14,
            MovezoLayout.pageHorizontalPadding,
            14,
          ),
          color: Colors.white,
          child: Row(
            children: [
              // A cancelled trip has no invoice.
              if (!_isCancelled) ...[
                Expanded(child: _invoiceButton()),
                const SizedBox(width: 12),
              ],
              Expanded(child: BookAgainButton(order: widget.order)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _invoiceButton() => OutlinedButton(
    key: const ValueKey('completed-trip-download-invoice'),
    onPressed: _isDownloadingInvoice ? null : _downloadInvoice,
    style: OutlinedButton.styleFrom(
      minimumSize: const Size.fromHeight(52),
      padding: const EdgeInsets.symmetric(horizontal: 8),
      side: BorderSide(color: colorsecondary, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    child: Text(
      _isDownloadingInvoice ? 'downloading_pdf'.tr() : 'download_invoice'.tr(),
      textAlign: TextAlign.center,
      style: TextStyle(
        color: colorsecondary,
        fontWeight: FontWeight.w700,
        fontSize: Fonts.sizeBold,
        fontFamily: Fonts.helveticaBold,
      ),
    ),
  );

  Widget _card(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: const Color(0xFFE6EAF0)),
    ),
    child: child,
  );

  Widget _locationRow({
    required bool pickup,
    required String contact,
    required String address,
    int? stopNumber,
    DateTime? time,
    String? timeLabelKey,
    bool connectBelow = false,
  }) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Marker with the vertical line down to the next point.
        SizedBox(
          width: 22,
          child: Column(
            children: [
              if (stopNumber != null)
                RoutePointMarker.stop(stopNumber, size: 22)
              else if (pickup)
                const RoutePointMarker.pickup(size: 22)
              else
                const RoutePointMarker.drop(size: 22),
              if (connectBelow)
                Expanded(
                  child: const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
                    child: MovezoDashedLine(
                      axis: Axis.vertical,
                      color: Color(0xFFD1D5DB),
                      thickness: 2,
                      dashLength: 4,
                      gapLength: 4,
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Padding(
            padding: EdgeInsets.only(bottom: connectBelow ? 14 : 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  contact,
                  style: TextStyle(
                    color: colorregulartext,
                    fontWeight: FontWeight.w700,
                    fontSize: Fonts.sizeBold,
                    fontFamily: Fonts.helveticaBold,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  address,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: Fonts.sizeRegular,
                    fontFamily: Fonts.helveticaRegular,
                    height: 1.3,
                  ),
                ),
                if (time != null) ...[
                  const SizedBox(height: 3),
                  Text(
                    [
                      if (timeLabelKey != null) timeLabelKey.tr(),
                      timeLabelKey == 'trip_time_scheduled'
                          ? DeliverySlots.describe(time)
                          : DateFormat('d MMM, h:mm a').format(time),
                    ].join(' · '),
                    key: ValueKey(
                      'completed-trip-time-${pickup ? 'pickup' : 'drop'}',
                    ),
                    style: const TextStyle(
                      color: _muted,
                      fontSize: Fonts.sizeRegular,
                      fontFamily: Fonts.helveticaRegular,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );

  /// One fare line: label on the left, amount right-aligned. Every line
  /// (including CGST / SGST / IGST) uses the same left edge, size and right
  /// edge so the label and amount columns line up. Digits are tabular.
  Widget _fareRow(String label, double? value, {bool bold = false}) {
    final style = TextStyle(
      color: colorregulartext,
      fontSize: bold ? 16 : Fonts.sizeBold,
      fontWeight: bold ? FontWeight.w700 : FontWeight.w400,
      fontFamily: bold ? Fonts.helveticaBold : Fonts.helveticaRegular,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Padding(
      padding: const EdgeInsets.only(bottom: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          ),
          const SizedBox(width: 12),
          Text(_money(value), textAlign: TextAlign.end, style: style),
        ],
      ),
    );
  }

  static String _plain(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  String _contact(
    Map<String, dynamic> location, {
    String fallback = 'Contact unavailable',
    String? side,
  }) {
    final contact = _firstMap([location['contact'], location['receiver']]);
    // `contacts.pickup` / `contacts.drop` from the trip API win.
    final apiContact = side == null
        ? const TripContact()
        : TripContact.fromTrip(_root, side);
    final name = _text([
      apiContact.name,
      location['contactName'],
      location['receiverName'],
      contact['fullName'],
      contact['name'],
    ], fallback: fallback);
    final phone = _text([
      apiContact.phone,
      location['contactPhone'],
      location['contactNumber'],
      location['receiverPhone'],
      contact['phone'],
      contact['phoneNumber'],
    ], fallback: '');
    return phone.isEmpty ? name : '$name · $phone';
  }

  String _address(Map<String, dynamic> location, String fallback) => _text([
    location['address'],
    location['formattedAddress'],
    location['name'],
    fallback,
  ]);

  static Map<String, dynamic> _map(dynamic value) => value is Map
      ? value.map((key, item) => MapEntry(key.toString(), item))
      : const {};

  static Map<String, dynamic> _firstMap(List<dynamic> values) {
    for (final value in values) {
      final map = _map(value);
      if (map.isNotEmpty) return map;
    }
    return const {};
  }
}
