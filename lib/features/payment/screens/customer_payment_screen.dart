import 'package:movezo/core/constants/common_images.dart';
import 'package:movezo/core/widgets/app_image_icon.dart';
import 'package:easy_localization/easy_localization.dart';
import '../../../core/constants/vehicle_policy.dart';
import '../../../core/constants/common_font.dart';
import 'package:flutter/material.dart';
import '../../../core/widgets/legal_consent.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_upi_india/flutter_upi_india.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utils/image_url_resolver.dart';
import '../../../routes/app_navigator.dart';
import '../../fare estimation/model/pricing_estimate_response.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../livetracking/screens/epod_invoice_screen.dart';
import '../../livetracking/provider/epod_invoice_provider.dart';
import '../../order/provider/orders_provider.dart';
import '../widgets/payment_sheets.dart';
import '../widgets/upi_qr_code.dart';
import '../../../core/services/api_error_message.dart';

class CustomerPaymentScreen extends StatefulWidget {
  const CustomerPaymentScreen({
    required this.tripId,
    required this.order,
    this.deliveryTarget,
    super.key,
  });

  final int tripId;
  final ShipmentOrder order;
  final Widget? deliveryTarget;

  @override
  State<CustomerPaymentScreen> createState() => _CustomerPaymentScreenState();
}

class _CustomerPaymentScreenState extends State<CustomerPaymentScreen> {
  bool _isLoadingUpiApps = false;
  bool _isCheckingEpod = false;
  bool _openedEpod = false;
  bool _handledCollection = false;
  FindingDriverProvider? _socket;

  String get _upiNote => widget.order.id.isEmpty
      ? 'Movezo payment'
      : 'Movezo ${widget.order.id} payment';

  @override
  void initState() {
    super.initState();
    // After the first frame: the payment may already have been collected.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _socket = context.read<FindingDriverProvider>()
        ..addListener(_onPaymentCollected);
      _onPaymentCollected();
    });
  }

  /// `payment.collected` for this trip: close any payment sheet, say so and
  /// continue to the ePOD.
  void _onPaymentCollected() {
    if (!mounted || _handledCollection || _openedEpod) return;
    if (_socket?.isPaymentCollected(widget.tripId) != true) return;
    _handledCollection = true;
    final route = ModalRoute.of(context);
    Navigator.of(context).popUntil((other) => other == route);
    _showMessage('payment_received'.tr());
    _continueToEpod();
  }

  /// The delivered vehicle's class, from the trip or the live booking.
  String? _vehicleClass(FindingDriverProvider socket) {
    final vehicle = widget.order.raw['vehicle'];
    final fromTrip =
        widget.order.raw['vehicleClass'] ??
        (vehicle is Map ? vehicle['vehicleClass'] : null);
    final otherTrip = socket.tripId != null && socket.tripId != widget.tripId;
    return fromTrip?.toString() ??
        (otherTrip ? null : socket.bookingVehicleClass);
  }

  VehicleQuote? _quote(PricingEstimateResponse? estimate) {
    if (estimate == null || estimate.vehicles.isEmpty) return null;
    for (final item in estimate.vehicles) {
      if (item.selected) return item;
    }
    return estimate.vehicles.first;
  }

  double _orderTotal(VehicleQuote? quote, _PaymentFareData apiFare) {
    if (apiFare.total > 0) return apiFare.total;
    if (quote != null && quote.total > 0) return quote.total;
    final value = widget.order.price?.replaceAll(RegExp(r'[^0-9.]'), '');
    return double.tryParse(value ?? '') ?? 0;
  }

  String _money(double amount) => NumberFormat.currency(
    locale: 'en_IN',
    symbol: '₹',
    decimalDigits: amount == amount.roundToDouble() ? 0 : 2,
  ).format(amount);

  Future<void> _continueToEpod() async {
    if (_isCheckingEpod || _openedEpod) return;
    setState(() => _isCheckingEpod = true);
    final provider = EpodInvoiceProvider();
    final ready = await provider.load(widget.tripId);
    final pending = provider.isPending;
    final error = provider.errorMessage;
    provider.dispose();
    if (!mounted) return;
    setState(() => _isCheckingEpod = false);
    if (!ready) {
      _showMessage(
        pending ? 'epod_not_submitted'.tr() : error ?? 'epod_load_failed'.tr(),
        error: !pending,
      );
      return;
    }
    _openedEpod = true;
    AppNavigator.pushReplacementRoute(
      context,
      MaterialPageRoute(
        builder: (_) =>
            widget.deliveryTarget ?? EpodInvoiceScreen(tripId: widget.tripId),
      ),
    );
  }

  String? _driverUpiAddress(Map<String, dynamic>? driver) {
    if (driver == null) return null;
    final payment = driver['paymentDetails'];
    final paymentMap = payment is Map
        ? payment.map((key, value) => MapEntry(key.toString(), value))
        : const <String, dynamic>{};
    for (final value in [
      driver['upiId'],
      driver['upiAddress'],
      driver['vpa'],
      paymentMap['upiId'],
      paymentMap['upiAddress'],
      paymentMap['vpa'],
    ]) {
      final text = value?.toString().trim() ?? '';
      if (text.contains('@') && text.split('@').length == 2) return text;
    }
    return null;
  }

  /// The driver's UPI ID from this trip's details, else from the live
  /// socket driver when the socket is on this trip (never another driver's).
  String? _tripUpiAddress(FindingDriverProvider socket) {
    final driver = widget.order.raw['driver'];
    final fromTrip = _driverUpiAddress(
      driver is Map
          ? driver.map((key, value) => MapEntry(key.toString(), value))
          : null,
    );
    if (fromTrip != null) return fromTrip;
    final otherTrip = socket.tripId != null && socket.tripId != widget.tripId;
    return otherTrip ? null : _driverUpiAddress(socket.assignedDriver);
  }

  /// Pay via UPI is hidden for now (cash only); set true to bring it back.
  static const _upiPaymentEnabled = false;

  /// The Pay Now popup (Paid in Cash / Pay via UPI) is hidden for now; set
  /// true to bring it back.
  static const _paymentSheetEnabled = false;

  /// Pay Now while the popup is hidden: only says what to pay the driver. The
  /// ePOD opens once the driver records the payment ([_onPaymentCollected]).
  void _showPayDriverMessage(double amount) {
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    if (amount <= 0) {
      _showMessage('fare_details_unavailable'.tr(), error: true);
      return;
    }
    _showMessage(
      'pay_amount_to_driver'.tr(namedArgs: {'amount': _money(amount)}),
    );
  }

  /// The "shipment completed" sheet with Paid in Cash (and Pay via UPI when
  /// [_upiPaymentEnabled]).
  void _showPaymentOptions({
    required FindingDriverProvider socket,
    required String driverName,
    required double amount,
  }) {
    showPaymentCompleteSheet(
      context,
      amount: _money(amount),
      onPaidInCash: _continueToEpod,
      onPayViaUpi: !_upiPaymentEnabled
          ? null
          : () => _showUpiSheet(
              socket: socket,
              driverName: driverName,
              amount: amount,
            ),
    );
  }

  void _showUpiSheet({
    required FindingDriverProvider socket,
    required String driverName,
    required double amount,
  }) {
    if (amount <= 0) {
      _showMessage('The payable amount is unavailable.', error: true);
      return;
    }
    // The sheet always opens; without a UPI ID its QR slot says unavailable.
    final upiAddress = _tripUpiAddress(socket);
    showUpiPaySheet(
      context,
      amount: _money(amount),
      driverName: driverName,
      qr: upiAddress == null
          ? null
          : UpiQrCode(
              key: const ValueKey('upi-sheet-qr'),
              data: upiPayLink(
                address: upiAddress,
                payeeName: driverName,
                amount: amount,
                note: _upiNote,
              ),
            ),
      onChooseApp: (choice) => _openUpiApps(
        socket: socket,
        driverName: driverName,
        amount: amount,
        preferredApp: switch (choice) {
          UpiAppChoice.phonePe => 'phonepe',
          UpiAppChoice.googlePay => 'google',
          UpiAppChoice.paytm => 'paytm',
          UpiAppChoice.more => null,
        },
      ),
    );
  }

  Future<void> _openUpiApps({
    required FindingDriverProvider socket,
    required String driverName,
    required double amount,
    String? preferredApp,
  }) async {
    final upiAddress = _tripUpiAddress(socket);
    if (upiAddress == null) {
      _showMessage('driver_upi_unavailable'.tr(), error: true);
      return;
    }
    if (amount <= 0) {
      _showMessage('The payable amount is unavailable.', error: true);
      return;
    }
    setState(() => _isLoadingUpiApps = true);
    try {
      var apps = await UpiPay.getInstalledUpiApplications(
        statusType: UpiApplicationDiscoveryAppStatusType.all,
      );
      if (!mounted) return;
      if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
        apps = apps
            .where((app) => app.upiApplication.discoveryCustomScheme != null)
            .toList(growable: false);
      }
      if (apps.isEmpty) {
        _showMessage('No UPI payment application is installed.', error: true);
        return;
      }
      ApplicationMeta? preferred;
      if (preferredApp != null) {
        for (final app in apps) {
          if (app.upiApplication
              .getAppName()
              .toLowerCase()
              .replaceAll(' ', '')
              .contains(preferredApp)) {
            preferred = app;
            break;
          }
        }
        if (preferred == null) {
          _showMessage(
            'upi_app_not_installed'.tr(
              namedArgs: {
                'app': preferredApp == 'google'
                    ? 'Google Pay'
                    : preferredApp == 'phonepe'
                    ? 'PhonePe'
                    : 'Paytm',
              },
            ),
            error: true,
          );
          return;
        }
      }
      final selectedApp =
          preferred ??
          await showModalBottomSheet<ApplicationMeta>(
            context: context,
            showDragHandle: true,
            backgroundColor: Colors.white,
            builder: (context) => SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'pay_using_upi'.tr(),
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Pay ${_money(amount)} to $driverName',
                      style: const TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 18),
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 3,
                            mainAxisSpacing: 12,
                            crossAxisSpacing: 12,
                            childAspectRatio: 1.1,
                          ),
                      itemCount: apps.length,
                      itemBuilder: (context, index) {
                        final app = apps[index];
                        return InkWell(
                          onTap: () => Navigator.pop(context, app),
                          borderRadius: BorderRadius.circular(12),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: const Color(0xFFE5E7EB),
                              ),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                app.iconImage(42),
                                const SizedBox(height: 7),
                                Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  child: Text(
                                    app.upiApplication.getAppName(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    textAlign: TextAlign.center,
                                    style: const TextStyle(
                                      fontSize: Fonts.sizeBold,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
          );
      if (!mounted || selectedApp == null) return;
      final response = await UpiPay.initiateTransaction(
        app: selectedApp.upiApplication,
        receiverUpiAddress: upiAddress,
        receiverName: driverName,
        transactionRef:
            'MOVEZO${widget.tripId}${DateTime.now().millisecondsSinceEpoch}',
        amount: amount.toStringAsFixed(2),
        transactionNote: _upiNote,
      );
      if (!mounted) return;
      switch (response.status) {
        case UpiTransactionStatus.success:
          _showMessage('payment_success'.tr());
          await _continueToEpod();
        case UpiTransactionStatus.submitted:
          _showMessage('payment_submitted'.tr());
        case UpiTransactionStatus.launched:
          _showMessage('upi_app_opened'.tr());
        case UpiTransactionStatus.failure:
        case UpiTransactionStatus.failedToLaunch:
        case null:
          _showMessage('The UPI payment was not completed.', error: true);
      }
    } catch (error) {
      if (mounted) {
        _showMessage(userFacingError(error), error: true);
      }
    } finally {
      if (mounted) setState(() => _isLoadingUpiApps = false);
    }
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: error ? Colors.red.shade700 : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final socket = context.watch<FindingDriverProvider>();
    final quote = _quote(socket.estimate);
    final apiFare = _PaymentFareData.fromTrip(widget.order.raw);
    final total = _orderTotal(quote, apiFare);
    final collected = socket.isPaymentCollected(widget.tripId);
    final driver = socket.assignedDriver;
    final avatar = ImageUrlResolver.resolve(
      driver?['profileImage'] ?? driver?['avatar'] ?? widget.order.driverAvatar,
    );
    final driverName =
        driver?['fullName']?.toString() ?? widget.order.driverName;

    return Scaffold(
      key: const ValueKey('customer-payment-screen'),
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: 'payment'.tr(),
        subtitle: 'payment_to_partner_subtitle'.tr(),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          8,
          MovezoLayout.pageHorizontalPadding,
          120,
        ),
        children: [
          _TripSummaryCard(
            avatar: avatar,
            driverName: driverName,
            order: widget.order,
          ),
          const SizedBox(height: 18),
          _FareBreakdownCard(
            quote: quote,
            apiFare: apiFare,
            total: total,
            money: _money,
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: _cardDecoration(),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'read_before_booking'.tr(),
                  style: const TextStyle(
                    color: Color(0xFF1745F5),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  [
                    switch (VehiclePolicy.freeWaitingMinutes(
                      _vehicleClass(socket),
                    )) {
                      final minutes? => 'booking_note_free_waiting'.tr(
                        args: ['$minutes'],
                      ),
                      null => 'booking_note_free_waiting_generic'.tr(),
                    },
                    'booking_payment_notes'.tr(),
                  ].join('\n'),
                  style: const TextStyle(
                    height: 1.5,
                    fontSize: Fonts.sizeRegular,
                  ),
                ),
                const SizedBox(height: 8),
                // Read-only link (T&C touchpoint: before Confirm & Pay).
                LegalNotice(
                  lead: 'legal_cancel_notice'.tr(),
                  documents: const [LegalDocument.cancellation],
                  tail: '.',
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            12,
            MovezoLayout.pageHorizontalPadding,
            12,
          ),
          color: Colors.white,
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (collected ? 'payment_received' : 'payable_amount').tr(),
                      style: const TextStyle(fontSize: Fonts.sizeRegular),
                    ),
                    Text(
                      total <= 0 ? '--' : _money(total),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              // Paid: no second payment, only the way on to the ePOD (it may
              // not be submitted yet).
              if (collected)
                FilledButton(
                  key: const ValueKey('customer-payment-view-epod'),
                  onPressed: _isCheckingEpod ? null : _continueToEpod,
                  style: FilledButton.styleFrom(
                    backgroundColor: colorsecondary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    (_isCheckingEpod ? 'epod_checking' : 'action_epod_title')
                        .tr(),
                  ),
                )
              else
                FilledButton.icon(
                  key: const ValueKey('customer-payment-pay-now'),
                  onPressed: _isLoadingUpiApps
                      ? null
                      : () => _paymentSheetEnabled
                            ? _showPaymentOptions(
                                socket: socket,
                                driverName: driverName,
                                amount: total,
                              )
                            : _showPayDriverMessage(total),
                  style: FilledButton.styleFrom(
                    backgroundColor: colorsecondary,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 22,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  iconAlignment: IconAlignment.end,
                  icon: _isLoadingUpiApps
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.arrow_forward, size: 18),
                  label: Text(
                    _isLoadingUpiApps
                        ? 'loading_payment_apps'.tr()
                        : 'pay_now'.tr(),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _socket?.removeListener(_onPaymentCollected);
    super.dispose();
  }
}

class _TripSummaryCard extends StatelessWidget {
  const _TripSummaryCard({
    required this.avatar,
    required this.driverName,
    required this.order,
  });

  final String avatar;
  final String driverName;
  final ShipmentOrder order;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: _cardDecoration(),
    child: Column(
      children: [
        Row(
          children: [
            CircleAvatar(
              radius: 20,
              backgroundImage: avatar.isEmpty ? null : NetworkImage(avatar),
              child: avatar.isEmpty
                  ? const AppImageIcon(CommonImages.user)
                  : null,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'driver_label'.tr(),
                    style: const TextStyle(fontSize: Fonts.sizeRegular),
                  ),
                  Text(
                    driverName,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ],
              ),
            ),
            if (order.id.isNotEmpty)
              Text(
                order.id,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
          ],
        ),
        const Divider(height: 24),
        Row(
          children: [
            const Icon(Icons.circle, color: Color(0xFF2452FF), size: 9),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                order.pickupLocationKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
        for (final stop in order.stopLocations) ...[
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(Icons.circle, color: Color(0xFFF59E0B), size: 9),
              const SizedBox(width: 8),
              Expanded(
                child: Text(stop, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
        ],
        const SizedBox(height: 6),
        Row(
          children: [
            const Icon(Icons.circle, color: Color(0xFFFF4040), size: 9),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                order.dropoffLocationKey,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _FareBreakdownCard extends StatelessWidget {
  const _FareBreakdownCard({
    required this.quote,
    required this.apiFare,
    required this.total,
    required this.money,
  });

  final VehicleQuote? quote;
  final _PaymentFareData apiFare;
  final double total;
  final String Function(double) money;

  @override
  Widget build(BuildContext context) {
    final breakdown = quote?.breakdown;
    // Once the trip API returns a fare summary, it is the final amount and
    // must win over the booking estimate retained in the socket provider.
    // The V2 trip response exposes tripFare + movezoFee + tax.amount rather
    // than the estimate's base/distance breakdown.
    final rows =
        (apiFare.hasTripFareSummary
                ? <(String, double)>[
                    // With a coupon the trip fare is listed before it, so
                    // the rows add up to the (already discounted) total.
                    ('Trip Fare', _PaymentFareData._tripFareRow(apiFare)),
                    (apiFare.couponLabel, -apiFare.couponDiscount),
                    ('Movezo Fee', apiFare.platformCharge),
                    ('Toll Charge', apiFare.tollCharge),
                    ('Protection Charge', apiFare.protectionCharge),
                    ...apiFare.extraCharges,
                    if (!apiFare.extraCharges.any(
                      _PaymentFareData._isStopCharge,
                    ))
                      (_PaymentFareData._stopLabel, 0),
                    ('Smart Return Saver', -apiFare.smartReturnDiscount),
                    ('Flex 15', -apiFare.waitAndSaveDiscount),
                    ('Capacity Share', -apiFare.capacityShareDiscount),
                    ('Eco Delivery', -apiFare.ecoDeliveryDiscount),
                    // Before tax, then the tax with its split.
                    if (apiFare.gst > 0)
                      ('Fare without tax', apiFare.fareWithoutTax),
                    (
                      apiFare.taxRatePercent > 0
                          ? 'GST (${apiFare.taxRatePercent.toStringAsFixed(apiFare.taxRatePercent.truncateToDouble() == apiFare.taxRatePercent ? 0 : 1)}%)'
                          : 'GST',
                      apiFare.gst,
                    ),
                    ('CGST', apiFare.cgst),
                    ('SGST', apiFare.sgst),
                    ('IGST', apiFare.igst),
                  ]
                : <(String, double)>[
                    ('Base Fare', breakdown?.baseFare ?? apiFare.baseFare),
                    (
                      'Distance Fare',
                      breakdown?.distanceFare ?? apiFare.distanceFare,
                    ),
                    ('Fuel Charge', breakdown?.fuel ?? apiFare.fuelCharge),
                    ('Toll Charge', breakdown?.toll ?? apiFare.tollCharge),
                    (
                      'Platform',
                      breakdown?.commission ?? apiFare.platformCharge,
                    ),
                    ('GST', apiFare.gst),
                    (
                      'Protection Charge',
                      breakdown?.protectionCharge ?? apiFare.protectionCharge,
                    ),
                    (
                      'Smart Return Saver',
                      -(breakdown?.discounts.smartReturn ??
                          apiFare.smartReturnDiscount),
                    ),
                    ('Flex 15', -apiFare.waitAndSaveDiscount),
                    ('Capacity Share', -apiFare.capacityShareDiscount),
                    ('Eco Delivery', -apiFare.ecoDeliveryDiscount),
                    (apiFare.couponLabel, -apiFare.couponDiscount),
                    (
                      _PaymentFareData._stopLabel,
                      _PaymentFareData._stopFee(apiFare),
                    ),
                  ])
            // Only charges the server sent: no Fuel / Toll / coupon line at
            // 0, except the stop charge which is always listed.
            .where(
              (row) => row.$2 != 0 || row.$1 == _PaymentFareData._stopLabel,
            )
            .toList();
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF111111),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Row(
            children: [
              const Icon(Icons.receipt_long, color: Colors.white, size: 18),
              const SizedBox(width: 8),
              Text(
                'fare_breakdown'.tr(),
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'fare_details_unavailable'.tr(),
                style: const TextStyle(color: Colors.white70),
              ),
            )
          else
            for (final row in rows)
              Padding(
                padding: const EdgeInsets.only(bottom: 5),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        row.$1,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                    Text(
                      money(row.$2),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
          const Divider(color: Colors.white30, height: 22),
          Row(
            children: [
              Expanded(
                child: Text(
                  'total_fare'.tr(),
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              Text(
                total <= 0 ? '--' : money(total),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          // How it is paid, when the trip says.
          for (final (label, value) in [
            ('payment_method_label'.tr(), apiFare.paymentMethod),
            ('payment_status_label'.tr(), apiFare.paymentStatus),
          ])
            if (value.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(color: Colors.white70),
                      ),
                    ),
                    Text(
                      value.replaceAll('_', ' ').toUpperCase(),
                      style: const TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
        ],
      ),
    );
  }
}

class _PaymentFareData {
  const _PaymentFareData({
    required this.tripFare,
    required this.baseFare,
    required this.distanceFare,
    required this.fuelCharge,
    required this.tollCharge,
    required this.platformCharge,
    required this.gst,
    required this.protectionCharge,
    required this.smartReturnDiscount,
    required this.waitAndSaveDiscount,
    required this.capacityShareDiscount,
    required this.ecoDeliveryDiscount,
    required this.couponDiscount,
    required this.couponLabel,
    required this.tripFareBeforePromo,
    required this.fareWithoutTax,
    required this.taxRatePercent,
    required this.cgst,
    required this.sgst,
    required this.igst,
    required this.extraCharges,
    required this.paymentMethod,
    required this.paymentStatus,
    required this.total,
  });

  final double tripFare;
  final double baseFare;
  final double distanceFare;
  final double fuelCharge;
  final double tollCharge;
  final double platformCharge;
  final double gst;
  final double protectionCharge;
  final double smartReturnDiscount;
  final double waitAndSaveDiscount;
  final double capacityShareDiscount;
  final double ecoDeliveryDiscount;

  /// Coupon savings (`promoCode.discountAmount` / `discountAmount`). The
  /// total is already after it.
  final double couponDiscount;
  final String couponLabel;
  final double tripFareBeforePromo;
  final double fareWithoutTax;
  final double taxRatePercent;
  final double cgst;
  final double sgst;
  final double igst;

  /// Any other `…Charge` / `…Fee` amount the server sent (waiting, loader,
  /// handling…), labelled from its key. Only non-zero ones are listed.
  final List<(String, double)> extraCharges;
  final String paymentMethod;
  final String paymentStatus;
  final double total;
  bool get hasTripFareSummary => tripFare > 0 && total > 0;

  factory _PaymentFareData.fromTrip(Map<String, dynamic> value) {
    final root = _unwrap(value);
    final pricing = _firstMap([
      root['pricing'],
      root['fare'],
      root['fareDetails'],
      root['payment'],
      root['quote'],
      root,
    ]);
    final breakdown = _firstMap([
      pricing['breakdown'],
      pricing['fareBreakdown'],
      root['breakdown'],
      root['fareBreakdown'],
      pricing,
    ]);
    final discounts = _firstMap([
      breakdown['discounts'],
      pricing['discounts'],
      root['discounts'],
    ]);
    final tax = _firstMap([pricing['tax'], breakdown['tax'], root['tax']]);
    return _PaymentFareData(
      tripFare: _number([
        pricing['tripFare'],
        breakdown['tripFare'],
        pricing['fareWithoutTax'],
      ]),
      baseFare: _number([breakdown['baseFare'], pricing['baseFare']]),
      distanceFare: _number([
        breakdown['distanceFare'],
        breakdown['distanceCharge'],
        pricing['distanceFare'],
      ]),
      fuelCharge: _number([
        breakdown['fuel'],
        breakdown['fuelCharge'],
        pricing['fuelCharge'],
      ]),
      tollCharge: _number([
        breakdown['toll'],
        breakdown['tollCharge'],
        pricing['tollCharge'],
      ]),
      platformCharge: _number([
        breakdown['commission'],
        breakdown['platform'],
        breakdown['platformFee'],
        breakdown['platformCharge'],
        breakdown['movezoFee'],
        pricing['platformFee'],
        pricing['movezoFee'],
      ]),
      gst: _number([
        breakdown['gst'],
        breakdown['gstAmount'],
        pricing['gst'],
        tax['amount'],
        tax['gstAmount'],
      ]),
      protectionCharge: _number([
        breakdown['protectionCharge'],
        breakdown['insuranceCharge'],
      ]),
      smartReturnDiscount: _positiveDiscount([
        discounts['smartReturn'],
        discounts['smartReturnDiscount'],
        breakdown['smartReturnDiscount'],
        pricing['smartReturnDiscount'],
      ]),
      waitAndSaveDiscount: _positiveDiscount([
        discounts['waitAndSave'],
        discounts['waitAndSaveDiscount'],
        breakdown['waitAndSaveDiscount'],
      ]),
      capacityShareDiscount: _positiveDiscount([
        discounts['capacityShare'],
        discounts['capacityShareDiscount'],
        breakdown['capacityShareDiscount'],
      ]),
      ecoDeliveryDiscount: _positiveDiscount([
        discounts['ecoDelivery'],
        discounts['ecoDeliveryDiscount'],
        breakdown['ecoDeliveryDiscount'],
      ]),
      couponDiscount: _positiveDiscount([
        _map(pricing['promoCode'])['discountAmount'],
        pricing['discountAmount'],
        _couponLine(pricing)['amount'],
      ]),
      couponLabel:
          _couponLine(pricing)['label']?.toString() ??
          (_map(pricing['promoCode'])['code'] == null
              ? 'coupon_row_plain'.tr()
              : 'coupon_row'.tr(
                  namedArgs: {'code': '${_map(pricing['promoCode'])['code']}'},
                )),
      tripFareBeforePromo: _number([pricing['tripFareBeforePromo']]),
      fareWithoutTax: _number([
        pricing['fareWithoutTax'],
        breakdown['fareWithoutTax'],
      ]),
      taxRatePercent: _number([tax['ratePercent'], tax['rate']]),
      cgst: _number([tax['cgst']]),
      sgst: _number([tax['sgst']]),
      igst: _number([tax['igst']]),
      extraCharges: _extraCharges([pricing, breakdown]),
      paymentMethod: _text([
        _map(root['payment'])['method'],
        root['paymentMethod'],
      ]),
      paymentStatus: _text([
        _map(root['payment'])['status'],
        root['paymentStatus'],
      ]),
      total: _number([
        pricing['totalFare'],
        pricing['totalAmount'],
        pricing['payableAmount'],
        pricing['grandTotal'],
        pricing['total'],
        root['totalFare'],
        root['totalAmount'],
        root['payableAmount'],
        root['grandTotal'],
        root['amount'],
      ]),
    );
  }

  static const _handledKeys = {
    'tripFare',
    'tripFareBeforePromo',
    'baseFare',
    'distanceFare',
    'distanceCharge',
    'fuel',
    'fuelCharge',
    'toll',
    'tollCharge',
    'commission',
    'platform',
    'platformFee',
    'platformCharge',
    'movezoFee',
    'convenienceFee',
    'protectionCharge',
    'insuranceCharge',
    'gst',
    'gstAmount',
    'fareWithoutTax',
    'totalFare',
    'totalFareBeforePromo',
    'totalAmount',
    'discountAmount',
  };

  static const _stopLabel = 'Stop charges';

  static bool _isStopCharge((String, double) row) =>
      row.$1.toLowerCase().contains('stop');

  static double _stopFee(_PaymentFareData fare) => fare.extraCharges
      .where(_isStopCharge)
      .fold<double>(0, (sum, row) => sum + row.$2);

  /// The "Trip Fare" row. The server's trip fare already includes the stop
  /// charge, which has a row of its own, so it is taken out here.
  static double _tripFareRow(_PaymentFareData fare) {
    final full = fare.couponDiscount > 0 && fare.tripFareBeforePromo > 0
        ? fare.tripFareBeforePromo
        : fare.tripFare;
    final stops = _stopFee(fare);
    if (stops <= 0 || stops > full) return full;
    return ((full - stops) * 100).round() / 100;
  }

  /// "waitingCharge" → "Waiting Charge": other charge / fee amounts the
  /// server sent that have no row of their own.
  static List<(String, double)> _extraCharges(List<Map<String, dynamic>> maps) {
    final found = <String, double>{};
    for (final map in maps) {
      for (final entry in map.entries) {
        final key = entry.key;
        final value = entry.value;
        if (_handledKeys.contains(key) ||
            value is! num ||
            value == 0 ||
            !RegExp(r'(Charge|Charges|Fee|Fees)$').hasMatch(key)) {
          continue;
        }
        found.putIfAbsent(
          key
              .replaceAllMapped(
                RegExp(r'([a-z])([A-Z])'),
                (m) => '${m[1]} ${m[2]}',
              )
              .replaceFirstMapped(RegExp(r'^.'), (m) => m[0]!.toUpperCase()),
          () => value.toDouble(),
        );
      }
    }
    // The extra-stop fee: `extraStops.totalFee`, else its `breakdown.items`
    // line. Shown once.
    if (!found.keys.any((key) => key.toLowerCase().contains('stop'))) {
      for (final map in maps) {
        final total = _number([_map(map['extraStops'])['totalFee']]);
        final items = map['items'] ?? _map(map['breakdown'])['items'];
        var fee = total;
        if (fee <= 0 && items is List) {
          for (final item in items) {
            final line = _map(item);
            if ('${line['code']}' == 'extraStopCharge') {
              fee = _number([line['amount']]);
            }
          }
        }
        if (fee > 0) {
          found[_stopLabel] = fee;
          break;
        }
      }
    }
    return [for (final entry in found.entries) (entry.key, entry.value)];
  }

  static String _text(List<dynamic> values) {
    for (final value in values) {
      final text = value?.toString().trim() ?? '';
      if (text.isNotEmpty && text != 'null') return text;
    }
    return '';
  }

  static Map<String, dynamic> _couponLine(Map<String, dynamic> pricing) {
    final list = pricing['discounts'];
    if (list is! List) return const {};
    for (final item in list) {
      final map = _map(item);
      if (map['code']?.toString() == 'promo_code') return map;
    }
    return const {};
  }

  static Map<String, dynamic> _unwrap(Map<String, dynamic> value) {
    for (final key in const ['data', 'trip', 'result', 'order']) {
      final nested = _map(value[key]);
      if (nested.isNotEmpty) return nested;
    }
    return value;
  }

  static Map<String, dynamic> _firstMap(List<dynamic> values) {
    for (final value in values) {
      final map = _map(value);
      if (map.isNotEmpty) return map;
    }
    return const {};
  }

  static Map<String, dynamic> _map(dynamic value) => value is Map
      ? value.map((key, item) => MapEntry(key.toString(), item))
      : const {};

  static double _number(List<dynamic> values) {
    for (final value in values) {
      final parsed = value is num
          ? value.toDouble()
          : double.tryParse(value?.toString() ?? '');
      if (parsed != null) return parsed;
    }
    return 0;
  }

  static double _positiveDiscount(List<dynamic> values) =>
      _number(values).abs();
}

BoxDecoration _cardDecoration() => BoxDecoration(
  color: Colors.white,
  borderRadius: BorderRadius.circular(14),
  boxShadow: [
    BoxShadow(
      color: Colors.black.withValues(alpha: 0.025),
      blurRadius: 12,
      offset: const Offset(0, 4),
    ),
  ],
);
