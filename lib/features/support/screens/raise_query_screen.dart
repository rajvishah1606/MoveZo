import 'dart:io';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/common_images.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/color_constant.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/widgets/movezo_bottom_sheet.dart';
import '../../../core/widgets/movezo_text_field.dart';
import '../../../routes/app_navigator.dart';
import '../../order/provider/orders_provider.dart';
import '../../profile/provider/profile_provider.dart';
import '../model/support_catalog.dart';
import '../provider/support_ticket_provider.dart';
import '../widgets/support_widgets.dart';
import 'request_submitted_screen.dart';

/// Raise Query form (Figma iPhone 17 – 136). Creates a support ticket
/// (`POST /support/tickets`) with the category, issue, optional booking
/// reference, description and photos.
class RaiseQueryScreen extends StatefulWidget {
  const RaiseQueryScreen({
    required this.category,
    required this.issue,
    this.provider,
    super.key,
  });

  final SupportCategory category;
  final SupportIssue issue;

  /// Injectable for tests; otherwise the app-wide provider (or a local one).
  final SupportTicketProvider? provider;

  @override
  State<RaiseQueryScreen> createState() => _RaiseQueryScreenState();
}

class _RaiseQueryScreenState extends State<RaiseQueryScreen> {
  static const maxPhotos = 4;
  static const maxPhotoBytes = 1024 * 1024;

  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _imagePicker = ImagePicker();
  final _photos = <XFile>[];
  late final SupportTicketProvider? _shared =
      _maybeRead<SupportTicketProvider>();
  late final SupportTicketProvider _provider =
      widget.provider ?? _shared ?? SupportTicketProvider();

  ShipmentOrder? _order;
  bool _submitted = false;
  String? _photoError;

  @override
  void initState() {
    super.initState();
    _descriptionController.addListener(_refreshErrors);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final profile = _maybeRead<ProfileProvider>();
      if (profile != null && _nameController.text.isEmpty) {
        _nameController.text = profile.fullName;
      }
      final orders = _maybeRead<OrdersProvider>();
      if (orders == null) return;
      // Only a real trip can be attached; an active order without a trip ID
      // ("Trip" placeholder) must not be preselected.
      final active = orders.activeOrder;
      if (active?.tripId != null) setState(() => _order ??= active);
      if (orders.history.isEmpty && !orders.isLoading) orders.loadOrders();
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    if (widget.provider == null && _shared == null) _provider.dispose();
    super.dispose();
  }

  T? _maybeRead<T>() {
    try {
      return context.read<T>();
    } catch (_) {
      return null;
    }
  }

  void _refreshErrors() {
    if (_submitted) setState(() {});
  }

  static const minDescription = 10;
  static const maxDescription = 500;

  String? get _descriptionError {
    final text = _descriptionController.text.trim();
    if (text.isEmpty) return 'describe_issue_validation'.tr();
    return text.length < minDescription ? 'v_dispute_desc'.tr() : null;
  }

  Future<void> _pickOrder() async {
    final orders = _maybeRead<OrdersProvider>();
    if (orders == null) return;
    final picked = await showMovezoModalBottomSheet<ShipmentOrder>(
      context: context,
      isScrollControlled: true,
      builder: (context) =>
          _OrderPickerSheet(orders: orders, selectedTripId: _order?.tripId),
    );
    if (picked != null && mounted) setState(() => _order = picked);
  }

  Future<void> _pickPhotos() async {
    final remaining = maxPhotos - _photos.length;
    if (remaining <= 0) return;
    try {
      final images = await _imagePicker.pickMultiImage(
        imageQuality: 82,
        limit: remaining,
      );
      if (!mounted || images.isEmpty) return;
      final accepted = <XFile>[];
      var tooLarge = false;
      for (final image in images) {
        if (await image.length() > maxPhotoBytes) {
          tooLarge = true;
          continue;
        }
        if (_photos.any((item) => item.path == image.path)) continue;
        accepted.add(image);
      }
      if (!mounted) return;
      setState(() {
        _photos.addAll(accepted.take(remaining));
        _photoError = tooLarge ? 'shipment_image_too_large'.tr() : null;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _photoError = 'support_photo_pick_failed'.tr());
      }
    }
  }

  Future<void> _submit() async {
    setState(() => _submitted = true);
    if (_descriptionError != null) return;
    final ok = await _provider.create(
      category: widget.category.apiCategory,
      issueType: widget.issue.id,
      orderReference: _order?.id,
      description: _descriptionController.text,
      files: List.of(_photos),
    );
    final ticket = _provider.lastCreated;
    if (!mounted || !ok || ticket == null) return;
    AppNavigator.pushReplacementRoute(
      context,
      MaterialPageRoute(
        builder: (_) => RequestSubmittedScreen(
          ticket: ticket,
          issueTitle: widget.issue.titleKey.tr(),
          orderLabel: (_order?.id.isEmpty ?? true) ? null : _order!.id,
          firstResponseSlaHours: _provider.firstResponseSlaHours,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _provider,
    builder: (context, _) => Scaffold(
      backgroundColor: colorbackground,
      appBar: CommonAppBar(
        title: 'support_raise_query'.tr(),
        subtitle: 'support_raise_query_header_sub'.tr(),
        subtitleMaxLines: 2,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(
          MovezoLayout.pageHorizontalPadding,
          8,
          MovezoLayout.pageHorizontalPadding,
          24,
        ),
        children: [
          SupportBanner(
            title: 'support_assist_title'.tr(),
            subtitle: 'support_raise_query_sub'.tr(),
            image: CommonImages.vehicleMiniTruck,
            backgroundImage: CommonImages.raiseQueryBanner,
            showChatButton: false,
            light: true,
          ),
          const SizedBox(height: 14),
          Text(
            'support_issue_details'.tr(),
            style: supportText(12, FontWeight.w700),
          ),
          const SizedBox(height: 8),
          SupportCard(
            padding: const EdgeInsets.all(8),
            child: Column(
              children: [
                _FieldBox(
                  label: 'support_full_name'.tr(),
                  child: MovezoTextField(
                    key: const ValueKey('support-name'),
                    controller: _nameController,
                    // The ticket is filed under the signed-in account's name.
                    readOnly: true,
                    style: supportText(11, FontWeight.w400),
                    textCapitalization: TextCapitalization.words,
                    decoration: _inputDecoration('support_full_name_hint'),
                  ),
                ),
                const SizedBox(height: 8),
                _FieldBox(
                  key: const ValueKey('support-order'),
                  // Optional: the ticket can be raised without a booking.
                  label: 'support_order_id_optional'.tr(),
                  onTap: _pickOrder,
                  trailing: const Icon(Icons.keyboard_arrow_down, size: 20),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      switch (_order) {
                        null => 'support_order_hint'.tr(),
                        // No Order ID from the server: name the route.
                        final order when order.id.isEmpty =>
                          '${order.pickupLocationKey} → ${order.dropoffLocationKey}',
                        final order => order.id,
                      },
                      style: _order == null
                          ? supportText(11, FontWeight.w400, supportMuted)
                          : supportText(11, FontWeight.w400),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                _FieldBox(
                  // Required field.
                  label: '${'support_describe'.tr()}*',
                  error: _submitted ? _descriptionError : null,
                  child: MovezoTextField(
                    key: const ValueKey('support-description'),
                    controller: _descriptionController,
                    minLines: 4,
                    maxLines: 6,
                    maxLength: maxDescription,
                    keyboardType: TextInputType.multiline,
                    style: supportText(11, FontWeight.w400),
                    decoration: _inputDecoration(
                      'support_describe_hint',
                    ).copyWith(counterText: ''),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text(
            'support_add_photos'.tr(),
            style: supportText(12, FontWeight.w600),
          ),
          const SizedBox(height: 8),
          SupportCard(
            padding: const EdgeInsets.all(8),
            child: SizedBox(
              height: 64,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (final photo in _photos) ...[
                    _PhotoThumb(
                      photo: photo,
                      onRemove: () => setState(() => _photos.remove(photo)),
                    ),
                    const SizedBox(width: 8),
                  ],
                  if (_photos.length < maxPhotos)
                    _UploadTile(onTap: _pickPhotos),
                ],
              ),
            ),
          ),
          if (_photoError != null) ...[
            const SizedBox(height: 6),
            _ErrorText(_photoError!),
          ],
          if (_provider.submitError != null) ...[
            const SizedBox(height: 12),
            _ErrorText(_provider.submitError!),
          ],
        ],
      ),
      // Submit stays at the bottom, above the keyboard.
      bottomNavigationBar: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            MovezoLayout.pageHorizontalPadding,
            8,
            MovezoLayout.pageHorizontalPadding,
            12,
          ),
          child: SupportPrimaryButton(
            key: const ValueKey('support-submit'),
            label: 'support_submit'.tr(),
            isLoading: _provider.isSubmitting,
            onPressed: _submit,
          ),
        ),
      ),
    ),
  );

  InputDecoration _inputDecoration(String hintKey) => InputDecoration(
    hintText: hintKey.tr(),
    hintStyle: supportText(11, FontWeight.w400, supportMuted),
    border: InputBorder.none,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(vertical: 4),
  );
}

/// Grey labelled input box with an optional inline error below it.
class _FieldBox extends StatelessWidget {
  const _FieldBox({
    required this.label,
    required this.child,
    this.onTap,
    this.trailing,
    this.error,
    super.key,
  });

  final String label;
  final Widget child;
  final VoidCallback? onTap;
  final Widget? trailing;
  final String? error;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Material(
        color: const Color(0xFFF7F7F8),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(8),
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 8, 10, 6),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: error != null ? Colors.red : Colors.transparent,
              ),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: supportText(8, FontWeight.w400, supportMuted),
                      ),
                      child,
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
          ),
        ),
      ),
      if (error != null) ...[const SizedBox(height: 4), _ErrorText(error!)],
    ],
  );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText(this.message);

  final String message;

  @override
  Widget build(BuildContext context) =>
      Text(message, style: supportText(10, FontWeight.w400, Colors.red));
}

class _PhotoThumb extends StatelessWidget {
  const _PhotoThumb({required this.photo, required this.onRemove});

  final XFile photo;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: 64,
    child: Stack(
      children: [
        Positioned.fill(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.file(
              File(photo.path),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) =>
                  Container(color: const Color(0xFFE5E7EB)),
            ),
          ),
        ),
        Positioned(
          top: 3,
          right: 3,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              width: 16,
              height: 16,
              decoration: const BoxDecoration(
                color: Colors.white,
                shape: BoxShape.circle,
              ),
              child: const SupportImage(
                CommonImages.clear,
                size: 10,
                color: supportTitle,
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _UploadTile extends StatelessWidget {
  const _UploadTile({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    key: const ValueKey('support-upload'),
    onTap: onTap,
    borderRadius: BorderRadius.circular(6),
    child: Container(
      width: 64,
      decoration: BoxDecoration(
        color: const Color(0xFFF7F7F8),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: supportCardBorder),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const SupportImage(
            CommonImages.addImage,
            size: 18,
            color: supportTitle,
          ),
          const SizedBox(height: 4),
          Text(
            'support_upload_media'.tr(),
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: supportText(8, FontWeight.w400, supportMuted),
          ),
        ],
      ),
    ),
  );
}

/// The newest [limit] of [orders] that have a trip ID (the dispute API needs
/// one), each trip once, newest first. Orders without a time keep their
/// place after the ones that have one.
List<ShipmentOrder> latestOrderChoices(
  List<ShipmentOrder> orders, {
  int limit = 15,
}) {
  final seen = <int>{};
  final unique = [
    for (final order in orders)
      if (order.tripId != null && seen.add(order.tripId!)) order,
  ];
  final indexed = unique.indexed.toList()
    ..sort((a, b) {
      final x = a.$2.time;
      final y = b.$2.time;
      if (x != null && y != null) {
        final byTime = y.compareTo(x);
        if (byTime != 0) return byTime;
      }
      return a.$1.compareTo(b.$1);
    });
  return [for (final entry in indexed.take(limit)) entry.$2];
}

/// Bottom sheet listing the customer's last 15 trips to attach to the query.
///
/// Loads the orders when none are known yet, and only lists trips with an
/// ID (the dispute API needs one).
class _OrderPickerSheet extends StatefulWidget {
  const _OrderPickerSheet({required this.orders, this.selectedTripId});

  final OrdersProvider orders;
  final int? selectedTripId;

  @override
  State<_OrderPickerSheet> createState() => _OrderPickerSheetState();
}

class _OrderPickerSheetState extends State<_OrderPickerSheet> {
  OrdersProvider get _orders => widget.orders;

  @override
  void initState() {
    super.initState();
    if (_choices.isEmpty && !_orders.isLoading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _orders.loadOrders();
      });
    }
  }

  /// Only the latest bookings are offered.
  static const maxOrders = 15;

  /// The customer's last [maxOrders] bookings with a trip ID, newest first.
  List<ShipmentOrder> get _choices => latestOrderChoices([
    if (_orders.activeOrder != null) _orders.activeOrder!,
    ..._orders.history,
  ], limit: maxOrders);

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _orders,
    builder: (context, _) {
      final choices = _choices;
      return SafeArea(
        top: false,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.7,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 10),
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0E0E0),
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 8, 4),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        'support_pick_order'.tr(),
                        style: supportText(16, FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const SupportImage(
                        CommonImages.clear,
                        size: 16,
                        color: supportTitle,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
                child: Text(
                  'support_pick_order_sub'.tr(),
                  style: supportText(10, FontWeight.w400, supportMuted),
                ),
              ),
              if (choices.isEmpty)
                _emptyState()
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
                    itemCount: choices.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) => _OrderOption(
                      order: choices[index],
                      selected: choices[index].tripId == widget.selectedTripId,
                      onTap: () => Navigator.pop(context, choices[index]),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    },
  );

  Widget _emptyState() {
    if (_orders.isLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 32),
        child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
      );
    }
    final failed = _orders.errorMessage != null;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
      child: Column(
        children: [
          const SupportIconBadge(CommonImages.vehicleMiniTruck, size: 44),
          const SizedBox(height: 10),
          Text(
            failed ? _orders.errorMessage! : 'support_no_orders'.tr(),
            textAlign: TextAlign.center,
            style: supportText(11, FontWeight.w400, supportMuted),
          ),
          if (failed) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => _orders.loadOrders(refresh: true),
              child: Text(
                'retry'.tr(),
                style: supportText(12, FontWeight.w600, supportBlue),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _OrderOption extends StatelessWidget {
  const _OrderOption({
    required this.order,
    required this.selected,
    required this.onTap,
  });

  final ShipmentOrder order;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: selected ? supportIconBackground : Colors.white,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: selected ? supportBlue : supportCardBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      key: ValueKey('support-order-${order.tripId}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            const SupportIconBadge(CommonImages.vehicleMiniTruck),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (order.id.isNotEmpty) ...[
                    Text(order.id, style: supportText(12, FontWeight.w700)),
                    const SizedBox(height: 2),
                  ],
                  Text(
                    [
                      order.pickupLocationKey,
                      ...order.stopLocations,
                      order.dropoffLocationKey,
                    ].join(' → '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: supportText(10, FontWeight.w400, supportMuted),
                  ),
                  if (order.timestamp.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      order.timestamp,
                      style: supportText(9, FontWeight.w400, supportMuted),
                    ),
                  ],
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.chevron_right,
              size: 20,
              color: selected ? supportBlue : supportTitle,
            ),
          ],
        ),
      ),
    ),
  );
}
