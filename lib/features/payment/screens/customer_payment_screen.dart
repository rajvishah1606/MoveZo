import 'package:easy_localization/easy_localization.dart';
import '../../../core/constants/common_font.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_upi_india/flutter_upi_india.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../routes/app_navigator.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../../livetracking/screens/epod_invoice_screen.dart';
import '../../livetracking/provider/epod_invoice_provider.dart';
import '../../order/model/order_details.dart';
import '../../order/provider/orders_provider.dart';
import '../../order/widgets/order_summary_cards.dart';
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

  /// The driver recorded the payment: the live event, or the trip says so.
  bool get _isPaid =>
      widget.order.isPaid ||
      (_socket?.isPaymentCollected(widget.tripId) ?? false);

  /// `payment.collected` for this trip: close any payment sheet, say so and
  /// continue to the ePOD.
  void _onPaymentCollected() {
    if (!mounted || _handledCollection || _openedEpod) return;
    if (!_isPaid) return;
    _handledCollection = true;
    final route = ModalRoute.of(context);
    Navigator.of(context).popUntil((other) => other == route);
    _showMessage('payment_received'.tr());
    _continueToEpod();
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
    final paid = _isPaid;
    // The socket can still hold another booking.
    final sameTrip = socket.tripId == null || socket.tripId == widget.tripId;
    final driver = sameTrip ? socket.assignedDriver : null;
    final vehicle = sameTrip ? socket.assignedVehicle : null;
    final details = OrderDetails.from(
      orderLabel: widget.order.id,
      statusLabel: 'delivered'.tr(),
      trip: widget.order.raw,
      estimate: sameTrip ? socket.estimate : null,
      assignedDriver: driver,
      assignedVehicle: vehicle,
    );
    final total = details.total ?? 0;
    final driverName = details.driverName ?? widget.order.driverName;

    return Scaffold(
      key: const ValueKey('customer-payment-screen'),
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: 'payment'.tr(),
        subtitle: paid ? null : 'payment_to_partner_subtitle'.tr(),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          8,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        children: [
          OrderDriverCard(
            details: details,
            trip: widget.order.raw,
            order: widget.order,
            tripId: widget.tripId,
            otp: null,
            driver: driver,
            vehicle: vehicle,
            showContactButtons: false,
          ),
          const SizedBox(height: 14),
          OrderFareCard(details: details),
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
                      (paid ? 'payment_received' : 'payable_amount').tr(),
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
              if (paid)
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
