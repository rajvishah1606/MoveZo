import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/constants/common_font.dart';
import '../../../core/services/api_error_message.dart';
import '../../../core/services/api_service.dart';
import '../../../core/widgets/movezo_confirm_dialog.dart';
import '../../order/provider/orders_provider.dart';
import '../../order/rebook/open_search_check.dart';

/// Home card for a booking that is still looking for a driver.
///
/// Trips (`GET /trips/active`) only exist once a partner accepts, so after an
/// app restart a booking that was still searching appeared nowhere and could
/// not be cancelled (QA M7/X9/D4). This card finds it through the bookings
/// made on this phone (`GET /loads/{id}`) and lets the customer cancel it
/// (`POST /loads/{id}/cancel`). Renders nothing when there is none.
class HomeOpenSearchCard extends StatefulWidget {
  const HomeOpenSearchCard({super.key, this.apiService, this.findOpenSearch});

  final ApiService? apiService;

  /// Test seam; defaults to [openDriverSearchLoadId].
  final Future<String?> Function()? findOpenSearch;

  @override
  State<HomeOpenSearchCard> createState() => _HomeOpenSearchCardState();
}

class _HomeOpenSearchCardState extends State<HomeOpenSearchCard>
    with WidgetsBindingObserver {
  String? _loadId;
  bool _cancelling = false;
  OrdersProvider? _orders;
  DateTime? _lastCheck;

  /// Home refreshes orders on tab return and resume; re-check at most this
  /// often so the card follows without a request per rebuild.
  static const Duration _minCheckGap = Duration(seconds: 10);

  ApiService get _api => widget.apiService ?? ApiService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final orders = _maybeOrders();
    if (!identical(orders, _orders)) {
      _orders?.removeListener(_onOrdersChanged);
      _orders = orders?..addListener(_onOrdersChanged);
    }
  }

  OrdersProvider? _maybeOrders() {
    try {
      return Provider.of<OrdersProvider>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _onOrdersChanged() {
    final last = _lastCheck;
    if (last != null && DateTime.now().difference(last) < _minCheckGap) {
      return;
    }
    _check();
  }

  @override
  void dispose() {
    _orders?.removeListener(_onOrdersChanged);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    _lastCheck = DateTime.now();
    final find =
        widget.findOpenSearch ??
        () => openDriverSearchLoadId(apiService: widget.apiService);
    final loadId = await find();
    if (mounted && loadId != _loadId) setState(() => _loadId = loadId);
  }

  Future<void> _cancel(String loadId) async {
    final confirmed = await showMovezoConfirmDialog(
      context,
      title: 'open_search_cancel_title'.tr(),
      message: 'open_search_cancel_body'.tr(args: [loadId]),
      cancelLabel: 'go_back'.tr(),
      confirmLabel: 'open_search_cancel_confirm'.tr(),
      cancelKey: const ValueKey('home-open-search-cancel-back'),
      confirmKey: const ValueKey('home-open-search-cancel-ok'),
    );
    if (!confirmed || !mounted) return;
    setState(() => _cancelling = true);
    try {
      await _api.post(ApiEndpoints.cancelLoad(loadId), {
        'reason': 'Cancelled from Home while searching',
      }, requiresAuth: true);
      if (!mounted) return;
      setState(() => _loadId = null);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text('open_search_cancelled'.tr()),
            behavior: SnackBarBehavior.floating,
          ),
        );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(userFacingError(error)),
            behavior: SnackBarBehavior.floating,
          ),
        );
      // It may have been accepted or expired meanwhile.
      await _check();
    } finally {
      if (mounted) setState(() => _cancelling = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final loadId = _loadId;
    if (loadId == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 20),
      child: Container(
        key: const ValueKey('home-open-search'),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE3E8FF)),
        ),
        child: Row(
          children: [
            const SizedBox(
              width: 24,
              height: 24,
              child: CircularProgressIndicator(
                strokeWidth: 2.5,
                color: Color(0xFF1648FF),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'open_search_card_title'.tr(),
                    style: const TextStyle(
                      fontSize: Fonts.sizeBold,
                      fontWeight: FontWeight.w700,
                      fontFamily: Fonts.helveticaBold,
                      color: Color(0xFF1F1F1F),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'open_search_card_body'.tr(args: [loadId]),
                    style: const TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: Color(0xFF6B7280),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            TextButton(
              key: const ValueKey('home-open-search-cancel'),
              onPressed: _cancelling ? null : () => _cancel(loadId),
              child: _cancelling
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text('open_search_cancel_action'.tr()),
            ),
          ],
        ),
      ),
    );
  }
}
