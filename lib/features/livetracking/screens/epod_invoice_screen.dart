import 'package:movezo/routes/app_navigator.dart';
import '../../../core/constants/common_font.dart';
import 'package:flutter/material.dart';
import 'package:easy_localization/easy_localization.dart';
import 'package:provider/provider.dart';
import '../../../core/constants/common_app_bar.dart';
import '../../../core/constants/color_constant.dart';
import '../../../core/constants/layout_constants.dart';
import '../../../core/utlis/localization_extension.dart'; // Adjust path based on your architecture
import '../../../core/utils/image_url_resolver.dart';
import '../../../core/utils/phone_mask.dart';
import '../../../core/services/shared_preferences.dart';
import '../../finding_driver/provider/finding_driver_provider.dart';
import '../model/epod_bundle.dart';
import '../../order/provider/orders_provider.dart';
import '../../order/services/invoice_download.dart';
import '../../profile/provider/profile_provider.dart';
import '../provider/epod_invoice_provider.dart';
import 'rate_trip_screen.dart';
import '../../office_shifting/screens/office_shifting_operations_screens.dart';
import '../../office_shifting/widgets/office_flow_widgets.dart';

class EpodInvoiceScreen extends StatefulWidget {
  const EpodInvoiceScreen({this.tripId, super.key});

  final int? tripId;

  @override
  State<EpodInvoiceScreen> createState() => _EpodInvoiceScreenState();
}

class _EpodInvoiceScreenState extends State<EpodInvoiceScreen> {
  late final EpodInvoiceProvider _provider;
  int? _tripId;
  bool _initialized = false;
  bool _isDownloadingInvoice = false;

  /// Delivery OTP from the trip API, for an ePOD response without one.
  String? _tripOtp;

  @override
  void initState() {
    super.initState();
    _provider = EpodInvoiceProvider();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    _tripId = widget.tripId ?? _tripIdFromRoute() ?? _tripIdFromSocket();
    if (_tripId != null) _loadEpod();
    // The GST Invoice title depends on the customer's verified GSTIN.
    ProfileProvider.ensureLoaded(context);
  }

  int? _tripIdFromRoute() {
    final value = ModalRoute.of(context)?.settings.arguments;
    if (value is int) return value;
    if (value is Map) {
      final tripId = value['tripId'];
      if (tripId is int) return tripId;
      return int.tryParse(tripId?.toString() ?? '');
    }
    return int.tryParse(value?.toString() ?? '');
  }

  int? _tripIdFromSocket() {
    try {
      return context.read<FindingDriverProvider>().tripId;
    } catch (_) {
      return null;
    }
  }

  Future<void> _loadEpod() async {
    final tripId = _tripId;
    if (tripId == null) return;
    final success = await _provider.load(tripId);
    if (!mounted) return;
    if (success) {
      await _loadMissingOtp(tripId);
      return;
    }
    if (_provider.isPending) {
      final messenger = ScaffoldMessenger.of(context);
      AppNavigator.pop(context);
      messenger.showSnackBar(
        SnackBar(content: Text('epod_not_submitted'.tr())),
      );
      return;
    }
    _showMessage(
      _provider.errorMessage ?? 'epod_load_failed'.tr(),
      error: true,
    );
  }

  Future<void> _loadMissingOtp(int tripId) async {
    if (_provider.bundle?.deliveryOtp != null || _socketOtp() != null) return;
    final Map<String, dynamic>? details;
    try {
      details = await context.read<OrdersProvider>().fetchTripDetails(tripId);
    } on ProviderNotFoundException {
      return;
    }
    if (!mounted || details == null) return;
    final otp = EpodBundle.otpFrom(details);
    if (otp != null) setState(() => _tripOtp = otp);
  }

  /// The drop OTP Live Tracking received for this trip.
  String? _socketOtp() {
    try {
      return context.read<FindingDriverProvider>().deliveryOtpForTrip(_tripId);
    } on ProviderNotFoundException {
      return null;
    }
  }

  /// The same invoice and View / Share choices as Completed trip.
  Future<void> _downloadPdf() async {
    if (_isDownloadingInvoice) return;
    final tripId = _tripId;
    if (tripId == null) {
      _showMessage('epod_trip_unavailable'.tr(), error: true);
      return;
    }
    setState(() => _isDownloadingInvoice = true);
    try {
      await downloadTripInvoice(
        context,
        tripId: tripId,
        epod: _provider.bundle,
      );
    } catch (_) {
      if (mounted) _showMessage('invoice_download_failed'.tr(), error: true);
    } finally {
      if (mounted) setState(() => _isDownloadingInvoice = false);
    }
  }

  void _showMessage(String message, {bool error = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
          backgroundColor: error ? Colors.red.shade700 : null,
        ),
      );
  }

  @override
  void dispose() {
    _provider.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider.value(
      value: _provider,
      child: Consumer<EpodInvoiceProvider>(
        builder: (context, provider, _) => _buildScaffold(context, provider),
      ),
    );
  }

  Widget _buildScaffold(BuildContext context, EpodInvoiceProvider provider) {
    final isGstCustomer = ProfileProvider.hasVerifiedGstin(context);
    final epod = provider.bundle;
    return Scaffold(
      backgroundColor: colorbackground,
      appBar: const CommonAppBar(
        title: "epod_invoice_title",
        subtitle: "epod_invoice_subtitle",
      ),
      body: SafeArea(
        child: Stack(
          children: [
            Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      MovezoLayout.pageHorizontalPadding,
                      16,
                      MovezoLayout.pageHorizontalPadding,
                      16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Completion Status Banner
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Expanded(
                                child: Row(
                                  children: [
                                    Container(
                                      width: 28,
                                      height: 28,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFEFF1FD),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.check_circle,
                                        color: Color(0xFF262AC1),
                                        size: 14,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            "delivery_completed".tr(),
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: Fonts.sizeBold,
                                              color: Color(0xFF1F1F1F),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Text(
                                            "delivery_success_msg".tr(),
                                            style: const TextStyle(
                                              fontSize: Fonts.sizeRegular,
                                              color: Color(0xFF1F1F1F),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFE2E4FF),
                                  borderRadius: BorderRadius.circular(4),
                                ),
                                child: Text(
                                  "badge_completed".tr(),
                                  style: const TextStyle(
                                    color: Color(0xFF262AC1),
                                    fontSize: Fonts.sizeBold,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // Delivery Summary Section Container Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.notes_rounded,
                                    color: Color(0xFF262AC1),
                                    size: 18,
                                  ),
                                  const SizedBox(width: 12),
                                  Text(
                                    "delivery_summary".tr(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: Fonts.sizeBold,
                                    ),
                                  ),
                                ],
                              ),
                              const Divider(
                                height: 22,
                                color: Color(0xFFEDEDED),
                              ),

                              _buildMediaGallery(epod),
                              const SizedBox(height: 16),

                              // Data Information Rows
                              _buildDetailRow(
                                icon: Icons.verified_user_outlined,
                                title: "delivery_otp".tr(),
                                // The code is proof, not something to show.
                                subtitle: _maskedOtp(
                                  epod?.deliveryOtp ?? _socketOtp() ?? _tripOtp,
                                ),
                                trailing: epod?.otpVerified == true
                                    ? _verifiedBadge()
                                    : null,
                              ),
                              for (final (index, stop) in _stopAddresses(
                                epod,
                              ).indexed) ...[
                                const Divider(height: 24),
                                _buildDetailRow(
                                  icon: Icons.alt_route,
                                  title: '${'stop'.tr()} ${index + 1}',
                                  subtitle: stop.localizeDigits(context),
                                ),
                              ],
                              const Divider(height: 24),
                              _buildDetailRow(
                                icon: Icons.location_on_outlined,
                                title:
                                    epod?.latitude != null &&
                                        epod?.longitude != null
                                    ? "delivery_location_gps".tr()
                                    : "delivery_location".tr(),
                                subtitle: _deliveryLocation(
                                  epod,
                                ).localizeDigits(context),
                              ),
                              const Divider(height: 24),
                              _buildDetailRow(
                                icon: Icons.access_time,
                                title: "delivery_time".tr(),
                                subtitle: _deliveryTime(
                                  epod,
                                ).localizeDigits(context),
                              ),
                              const Divider(height: 24),
                              _buildDetailRow(
                                icon: Icons.person_outline,
                                title: "receiver_details".tr(),
                                subtitle: _receiverDetails(
                                  epod,
                                ).localizeDigits(context),
                              ),
                              // Only when a signature was captured.
                              if (ImageUrlResolver.resolve(
                                epod?.signatureUrl,
                              ).isNotEmpty) ...[
                                const Divider(height: 24),
                                _buildDetailRow(
                                  icon: Icons.border_color_outlined,
                                  title: "receiver_signature".tr(),
                                  subtitle: '',
                                  trailing: _buildSignature(epod?.signatureUrl),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        if (epod?.hasInvoiceData == true)
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.notes_rounded,
                                          color: Color(0xFF262AC1),
                                          size: 18,
                                        ),
                                        const SizedBox(width: 12),
                                        Text(
                                          // GST Invoice only for a verified
                                          // GSTIN; others see a plain Invoice.
                                          (isGstCustomer
                                                  ? "gst_invoice"
                                                  : "invoice_title")
                                              .tr(),
                                          key: const ValueKey(
                                            'epod-invoice-title',
                                          ),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: Fonts.sizeBold,
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (isGstCustomer &&
                                        epod?.ewayGenerated == true)
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFE8F5E9),
                                          borderRadius: BorderRadius.circular(
                                            6,
                                          ),
                                        ),
                                        child: Text(
                                          "eway_generated".tr(),
                                          style: const TextStyle(
                                            color: Color(0xFF2E7D32),
                                            fontSize: Fonts.sizeBold,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 16),
                                Row(
                                  children: [
                                    Expanded(
                                      child: _buildInvoiceCol(
                                        "invoice_no".tr(),
                                        _display(
                                          epod?.invoiceNumber,
                                        ).localizeDigits(context),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: _buildInvoiceCol(
                                        "invoice_date".tr(),
                                        _invoiceDate(
                                          epod,
                                        ).localizeDigits(context),
                                      ),
                                    ),
                                  ],
                                ),
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 14),
                                  child: Divider(height: 1),
                                ),
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Text(
                                      "total_amount".tr(),
                                      style: TextStyle(
                                        fontSize: Fonts.sizeRegular,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.grey.shade500,
                                      ),
                                    ),
                                    Text(
                                      _totalAmount(
                                        epod,
                                      ).localizeDigits(context),
                                      style: const TextStyle(
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                        color: Colors.black,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        if (epod?.hasInvoiceData == true)
                          const SizedBox(height: 16),

                        // Bottom Quick Action Blocks
                        Row(
                          children: [
                            Expanded(
                              child: _buildActionBlock(
                                icon: Icons.file_download_outlined,
                                iconColor: Colors.white,
                                bgColor: const Color(0xFF1648FF),
                                title: "btn_download_invoice".tr(),
                                subtitle: _isDownloadingInvoice
                                    ? 'downloading_pdf'.tr()
                                    : "save_pdf".tr(),
                                isLoading: _isDownloadingInvoice,
                                onTap: _isDownloadingInvoice
                                    ? null
                                    : _downloadPdf,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: _buildActionBlock(
                                icon: Icons.warning_rounded,
                                iconColor: Colors.white,
                                bgColor: const Color(0xFFEF4444),
                                title: "btn_raise_dispute".tr(),
                                subtitle: "need_support".tr(),
                                onTap: () => AppNavigator.pushRoute(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        OfficeDisputeScreen(tripId: _tripId),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),

                // Bottom CTA Row Fixed Bar
                Container(
                  decoration: movezoBottomSurfaceDecoration,
                  padding: const EdgeInsets.symmetric(
                    horizontal: MovezoLayout.pageHorizontalPadding,
                    vertical: 20,
                  ),
                  child: Row(
                    children: [
                      const Expanded(
                        child: SkipToHomeButton(key: ValueKey('epod-skip')),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        flex: 2,
                        child: SizedBox(
                          height: 45,
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: primaryGradient,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: ElevatedButton(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.transparent,
                                shadowColor: Colors.transparent,
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              onPressed: () {
                                AppNavigator.pushRoute(
                                  context,
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        RateTripScreen(tripId: _tripId),
                                  ),
                                );
                              },
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  const Icon(
                                    Icons.star_border,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  const SizedBox(width: 8),
                                  Flexible(
                                    child: Text(
                                      "rate_now".tr(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (provider.isLoading)
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: LinearProgressIndicator(minHeight: 2),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildMediaGallery(EpodBundle? epod) {
    final media = epod?.mediaUrls.take(4).toList() ?? const <String>[];
    if (media.isEmpty) {
      return Container(
        height: 64,
        width: double.infinity,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xFFF8FAFC),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          'epod_no_media'.tr(),
          style: TextStyle(
            fontSize: Fonts.sizeRegular,
            color: Colors.grey.shade500,
          ),
        ),
      );
    }
    // Four equal square-ish tiles with rounded corners and a hairline border
    // (Figma ePOD & Invoice); fewer photos leave the rest of the row empty.
    const slots = 4;
    const gap = 10.0;
    return Row(
      children: List.generate(slots, (index) {
        final tile = index < media.length
            ? Container(
                key: ValueKey('epod-media-$index'),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE3E3E3)),
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(13),
                  child: _authenticatedImage(
                    ImageUrlResolver.resolve(media[index]),
                    height: double.infinity,
                    width: double.infinity,
                    fit: BoxFit.cover,
                    errorBuilder: () => Container(
                      color: const Color(0xFFF1F5F9),
                      child: const Icon(Icons.broken_image_outlined, size: 20),
                    ),
                  ),
                ),
              )
            : const SizedBox.shrink();
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(right: index == slots - 1 ? 0 : gap),
            child: AspectRatio(aspectRatio: 0.94, child: tile),
          ),
        );
      }),
    );
  }

  Widget _verifiedBadge() => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
    decoration: BoxDecoration(
      color: const Color(0xFFE8F5E9),
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      'verified'.tr(),
      style: const TextStyle(
        color: Color(0xFF2E7D32),
        fontSize: Fonts.sizeBold,
        fontWeight: FontWeight.bold,
      ),
    ),
  );

  Widget _buildSignature(String? signatureUrl) {
    final resolved = ImageUrlResolver.resolve(signatureUrl);
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: _authenticatedImage(
        resolved,
        width: 80,
        height: 32,
        fit: BoxFit.cover,
        errorBuilder: () =>
            Container(width: 80, height: 32, color: const Color(0xFFE2E8F0)),
      ),
    );
  }

  Widget _authenticatedImage(
    String url, {
    required double height,
    double? width,
    required BoxFit fit,
    required Widget Function() errorBuilder,
  }) {
    return FutureBuilder<String?>(
      future: AppPreferences.getAccessToken(),
      builder: (context, snapshot) {
        final token = snapshot.data;
        return Image.network(
          url,
          width: width,
          height: height,
          fit: fit,
          headers:
              url.startsWith('https://api.movezo.in/') &&
                  token?.isNotEmpty == true
              ? {'Authorization': 'Bearer $token'}
              : null,
          errorBuilder: (_, __, ___) => errorBuilder(),
        );
      },
    );
  }

  String _display(String? value) =>
      value?.trim().isNotEmpty == true ? value!.trim() : '--';

  static String _maskedOtp(String? code) =>
      code == null || code.isEmpty ? '--' : '•' * code.length;

  /// The captured GPS point (with the address when sent), else the address.
  String _deliveryLocation(EpodBundle? epod) {
    final address = epod?.deliveryAddress?.trim() ?? '';
    final latitude = epod?.latitude;
    final longitude = epod?.longitude;
    final point = latitude == null || longitude == null
        ? ''
        : '${latitude.toStringAsFixed(6)}, ${longitude.toStringAsFixed(6)}';
    final text = [point, address].where((part) => part.isNotEmpty).join('\n');
    return text.isEmpty ? '--' : text;
  }

  /// ePOD stops win; otherwise the live booking's stops are used when it is
  /// the same trip (completed trips opened from history have no fallback).
  List<String> _stopAddresses(EpodBundle? epod) {
    final fromEpod = epod?.stopAddresses ?? const <String>[];
    if (fromEpod.isNotEmpty) return fromEpod;
    try {
      final socket = context.read<FindingDriverProvider>();
      if (_tripId == null || socket.tripId != _tripId) return const [];
      return [
        for (final stop in socket.routeStops)
          if (stop.address.trim().isNotEmpty) stop.address.trim(),
      ];
    } catch (_) {
      return const [];
    }
  }

  String _deliveryTime(EpodBundle? epod) => epod?.capturedAt == null
      ? '--'
      : DateFormat('dd MMM yyyy, hh:mm a').format(epod!.capturedAt!);

  /// "Name | ******3456": only the last four digits of the mobile show.
  String _receiverDetails(EpodBundle? epod) {
    final values =
        [
              epod?.receiverName,
              maskPhone(epod?.receiverPhone, showCountryCode: false),
            ]
            .whereType<String>()
            .map((value) => value.trim())
            .where((value) => value.isNotEmpty)
            .toList();
    return values.isEmpty ? '--' : values.join(' | ');
  }

  String _invoiceDate(EpodBundle? epod) => epod?.invoiceDate == null
      ? '--'
      : DateFormat('dd MMM yyyy').format(epod!.invoiceDate!);

  String _totalAmount(EpodBundle? epod) {
    final amount = epod?.totalAmount;
    if (amount == null) return '--';
    if ((epod?.currency ?? 'INR').toUpperCase() == 'INR') {
      return NumberFormat.currency(
        locale: 'en_IN',
        symbol: '₹',
        decimalDigits: amount % 1 == 0 ? 0 : 2,
      ).format(amount);
    }
    return '${epod!.currency} ${NumberFormat('#,##0.##').format(amount)}';
  }

  Widget _buildDetailRow({
    required IconData icon,
    required String title,
    required String subtitle,
    Widget? trailing,
  }) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: const BoxDecoration(
            color: Color(0xFFEFF1FD),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: const Color(0xFF262AC1), size: 17),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: Fonts.sizeBold,
                  color: Color(0xFF1F1F1F),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              if (subtitle.isNotEmpty)
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: Fonts.sizeRegular,
                    fontWeight: FontWeight.w400,
                    color: Color(0xFF4F4F53),
                  ),
                ),
            ],
          ),
        ),
        if (trailing != null) trailing,
      ],
    );
  }

  Widget _buildInvoiceCol(String label, String code) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: Fonts.sizeBold,
            color: Colors.grey.shade400,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          code,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: Fonts.sizeBold,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildActionBlock({
    required IconData icon,
    required Color iconColor,
    required Color bgColor,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    bool isLoading = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: bgColor,
                borderRadius: BorderRadius.circular(6),
              ),
              child: isLoading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        color: iconColor,
                        strokeWidth: 2,
                      ),
                    )
                  : Icon(icon, color: iconColor, size: 16),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: Fonts.sizeBold,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF1F1F1F),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: Fonts.sizeRegular,
                      color: Color(0xFF4F4F53),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
