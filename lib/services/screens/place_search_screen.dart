import 'package:movezo/core/widgets/app_image_icon.dart';
import 'dart:async';
import '../../core/constants/common_font.dart';

import 'package:easy_localization/easy_localization.dart';
import 'package:flutter/material.dart';
import 'package:movezo/core/constants/common_images.dart';
import 'package:provider/provider.dart';

import '../../core/constants/color_constant.dart';
import '../../core/constants/common_app_bar.dart';
import '../../core/constants/layout_constants.dart';
import '../../core/widgets/movezo_text_field.dart';
import '../../features/address/model/address_listmodel.dart';
import '../../features/address/model/recent_address_model.dart';
import '../../features/address/provider/address_provider.dart';
import '../../features/address/provider/recent_address_provider.dart';
import '../../features/home/provider/home_provider.dart';
import '../../features/profile/provider/profile_provider.dart';
import '../../routes/app_navigator.dart';
import '../../routes/app_pages.dart';
import '../../core/services/google_places_service.dart';

class PlaceSearchScreen extends StatefulWidget {
  const PlaceSearchScreen({
    super.key,
    this.title = 'Search Location',
    this.returnSelection = false,
    this.purpose = RecentAddressType.pickup,
  });

  final String title;
  final bool returnSelection;
  final RecentAddressType purpose;

  @override
  State<PlaceSearchScreen> createState() => _PlaceSearchScreenState();
}

class _PlaceSearchScreenState extends State<PlaceSearchScreen> {
  final GooglePlacesService _placesService = GooglePlacesService();
  final TextEditingController _searchController = TextEditingController();
  List<dynamic> _suggestions = [];
  bool _isSearching = false;

  /// Translation key shown when the last search failed (not "no matches").
  String? _searchError;

  /// The query whose search has finished; null while typing or loading.
  String? _completedQuery;
  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadRecent());
  }

  Future<void> _loadRecent() async {
    _maybeProfile()?.fetchProfile();
    final provider = context.read<AddressProvider>();
    // Recent addresses for this screen only: pickups on "From", drops on
    // "To" (GET /users/me/recent-addresses?type=pickup|drop).
    final recent = context.read<RecentAddressProvider>();
    unawaited(recent.fetch(type: widget.purpose));
    final success = await provider.fetchAddresses();
    if (!success && mounted) _showError(provider.errorMessage);
  }

  ProfileProvider? _maybeProfile() {
    try {
      return context.read<ProfileProvider>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  /// Saved addresses are shown with the same card and selection flow the
  /// recent-address history used.
  RecentAddressModel _fromSaved(AddressModel saved, ProfileProvider? profile) {
    return RecentAddressModel(
      id: saved.id,
      type: widget.purpose,
      address: saved.fullAddress.trim().isNotEmpty
          ? saved.fullAddress
          : [
              saved.line1,
              saved.line2,
              saved.city,
              saved.state,
            ].where((part) => part.trim().isNotEmpty).join(', '),
      // Without a full address, [address] already includes the landmark.
      landmark: saved.fullAddress.trim().isEmpty ? '' : saved.landmark,
      pincode: saved.postalCode,
      city: saved.city,
      state: saved.state,
      country: saved.country,
      latitude: saved.latitude,
      longitude: saved.longitude,
      label: saved.label.trim().isEmpty ? saved.type.name : saved.label,
      // Saved addresses carry no contact of their own, so fall back to the
      // logged-in customer's name and mobile (as in the Figma card).
      name: saved.name.trim().isNotEmpty
          ? saved.name
          : (profile?.fullName ?? ''),
      phone: saved.phone.trim().isNotEmpty
          ? saved.phone
          : (profile?.localMobileNumber ?? ''),
    );
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _completedQuery = null;
    setState(() {});
    if (query.trim().isEmpty) {
      setState(() {
        _suggestions = [];
        _isSearching = false;
        _searchError = null;
      });
      return;
    }
    _debounce = Timer(const Duration(milliseconds: 400), () async {
      if (!mounted) return;
      setState(() => _isSearching = true);
      List<dynamic> results = const [];
      String? error;
      try {
        results = await _placesService.searchPlaces(query);
      } on PlacesSearchException {
        error = 'place_search_failed';
      } catch (_) {
        error = 'place_search_failed';
      }
      if (!mounted || _searchController.text != query) return;
      setState(() {
        _suggestions = results;
        _searchError = error;
        _completedQuery = query;
        _isSearching = false;
      });
    });
  }

  Future<void> _selectGooglePlace(dynamic suggestion) async {
    final prediction = suggestion['placePrediction'];
    final placeId = prediction?['placeId']?.toString();
    if (placeId == null || placeId.isEmpty) return;

    showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (_) => const Center(child: CircularProgressIndicator()),
    );
    final details = await _placesService.getPlaceDetails(placeId);
    if (!mounted) return;
    AppNavigator.pop(context);
    if (details == null) return;

    final recent = RecentAddressModel(
      id: '',
      type: widget.purpose,
      address:
          details['formattedAddress']?.toString() ??
          details['displayName']?['text']?.toString() ??
          '',
      pincode: _component(details, const ['postal_code']),
      city: _component(details, const [
        'locality',
        'postal_town',
        'administrative_area_level_2',
      ]),
      state: _component(details, const ['administrative_area_level_1']),
      country: _component(details, const ['country']),
      latitude: _number(details['location']?['latitude']),
      longitude: _number(details['location']?['longitude']),
      placeId: placeId,
    );

    // The Pickup/Drop detail screens record the entry themselves, with the
    // Save-as label and details; recording here first would leave an
    // unlabelled duplicate that the list shows as "Other".
    if (widget.returnSelection) {
      final provider = context.read<RecentAddressProvider>();
      final recorded = await provider.record(recent);
      if (!mounted) return;
      if (!recorded) _showError(provider.errorMessage);
    }
    _complete(recent);
  }

  void _complete(RecentAddressModel address) {
    final selection = SelectedLocation(
      address: address.address,
      latitude: address.latitude ?? 0,
      longitude: address.longitude ?? 0,
      pincode: address.pincode,
      city: address.city,
      state: address.state,
      country: address.country,
      name: address.name,
      phone: address.phone,
    );
    if (widget.returnSelection) {
      AppNavigator.pop(context, selection);
      return;
    }

    if (widget.purpose == RecentAddressType.drop) {
      AppNavigator.push(context, Routes.dropLocationSave, arguments: selection);
      return;
    }

    AppNavigator.push(context, Routes.pickUpLocationSave, arguments: selection);
  }

  void _selectRecent(RecentAddressModel address) {
    if (widget.returnSelection) {
      _complete(address);
      return;
    }

    final homeProvider = context.read<HomeProvider>();
    if (widget.purpose == RecentAddressType.drop) {
      final fullAddress = _composeAddress(address);
      final selection = SelectedLocation(
        address: fullAddress,
        latitude: address.latitude ?? 0,
        longitude: address.longitude ?? 0,
        pincode: address.pincode,
        city: address.city,
        state: address.state,
        country: address.country,
        name: address.name,
        phone: address.phone,
      );
      AppNavigator.push(context, Routes.dropLocationSave, arguments: selection);
      return;
    } else {
      homeProvider.setPickupLocation(
        address: address.address,
        latitude: address.latitude ?? 0,
        longitude: address.longitude ?? 0,
        pin: address.pincode,
        city: address.city,
      );
    }
    AppNavigator.popToFirst(context);
  }

  String _composeAddress(RecentAddressModel address) {
    return [
      address.houseApartmentShop.trim(),
      address.society.trim(),
      address.address.trim(),
      address.landmark.trim().isEmpty
          ? null
          : 'Near ${address.landmark.trim()}',
    ].whereType<String>().where((part) => part.isNotEmpty).join(', ');
  }

  String _component(Map<String, dynamic> details, List<String> acceptedTypes) {
    final components = details['addressComponents'];
    if (components is! List) return '';
    for (final component in components.whereType<Map>()) {
      final types = component['types'];
      if (types is List && types.any(acceptedTypes.contains)) {
        return (component['longText'] ?? component['shortText'] ?? '')
            .toString();
      }
    }
    return '';
  }

  double? _number(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');

  void _showError(String? message) {
    if (message == null || message.isEmpty) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: Colors.red.shade700,
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final saved = context.watch<AddressProvider>();
    final profile = context.watch<ProfileProvider?>();
    final profileReady = profile != null && profile.hasLoaded;
    final savedAddresses = saved.distinctAddresses
        .map((address) => _fromSaved(address, profileReady ? profile : null))
        .toList();
    final recentState = context.watch<RecentAddressProvider>();
    // Not repeated from Saved Address (same place).
    bool isSaved(RecentAddressModel r) => savedAddresses.any(
      (a) =>
          a.address.trim().toLowerCase() == r.address.trim().toLowerCase() ||
          (a.latitude != null &&
              a.latitude == r.latitude &&
              a.longitude == r.longitude),
    );
    final recentAddresses = [
      for (final r in recentState.addresses)
        if (r.type == widget.purpose && !isSaved(r)) r,
    ];
    final showRecent = _searchController.text.trim().isEmpty;
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8F9),
      appBar: CommonAppBar(
        titleWidget: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: MovezoTextField(
            controller: _searchController,
            autofocus: true,
            style: const TextStyle(fontSize: Fonts.sizeBold),
            decoration: InputDecoration(
              hintText: '${widget.title}...',
              hintStyle: const TextStyle(fontSize: Fonts.sizeBold),
              isDense: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
              labelStyle: TextStyle(color: colorPlaceHolder),
            ),
            onChanged: _onSearchChanged,
          ),
        ),
        actionIcon: _searchController.text.isNotEmpty
            ? CommonImages.clear
            : null,
        onActionTap: () {
          _searchController.clear();
          _onSearchChanged('');
        },
      ),
      body: Column(
        children: [
          if (_isSearching || saved.isLoading || recentState.isLoading)
            const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: showRecent
                ? _AddressSections(
                    saved: savedAddresses,
                    recent: recentAddresses,
                    onSelect: _selectRecent,
                  )
                : _suggestions.isEmpty &&
                      !_isSearching &&
                      _completedQuery != null
                ? _SearchMessage(
                    _searchError ?? 'place_search_no_results',
                    isError: _searchError != null,
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: MovezoLayout.pageHorizontalPadding,
                    ),
                    itemCount: _suggestions.length,
                    itemBuilder: (_, index) {
                      final item = _suggestions[index];
                      final text =
                          item['placePrediction']?['text']?['text'] ?? '';
                      return ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const AppImageIcon(CommonImages.map_icon),
                        title: Text(text),
                        onTap: () => _selectGooglePlace(item),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

/// Saved Address, then Recent Addresses; a section with nothing in it is
/// hidden together with its heading.
class _AddressSections extends StatelessWidget {
  const _AddressSections({
    required this.saved,
    required this.recent,
    required this.onSelect,
  });

  final List<RecentAddressModel> saved;
  final List<RecentAddressModel> recent;
  final ValueChanged<RecentAddressModel> onSelect;

  @override
  Widget build(BuildContext context) {
    if (saved.isEmpty && recent.isEmpty) return const SizedBox.shrink();
    Widget heading(String key) => Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 8),
      child: Text(
        key.tr(),
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
    );
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        MovezoLayout.pageHorizontalPadding,
        16,
        MovezoLayout.pageHorizontalPadding,
        24,
      ),
      children: [
        if (saved.isNotEmpty) ...[
          heading('saved_address_heading'),
          for (final address in saved)
            _RecentAddressCard(
              address: address,
              onTap: () => onSelect(address),
            ),
        ],
        if (recent.isNotEmpty) ...[
          heading('recent_addresses'),
          for (final address in recent)
            _RecentAddressCard(
              address: address,
              onTap: () => onSelect(address),
            ),
        ],
      ],
    );
  }
}

class _RecentAddressCard extends StatelessWidget {
  const _RecentAddressCard({required this.address, required this.onTap});

  final RecentAddressModel address;
  final VoidCallback onTap;

  String _title() {
    final label = address.label.trim().toLowerCase();
    if (label == 'home' || label == 'office' || label == 'other') {
      return 'type_$label'.tr();
    }
    if (address.label.trim().isNotEmpty) return address.label.trim();
    return 'type_other'.tr();
  }

  @override
  Widget build(BuildContext context) {
    final metadata = [
      address.name,
      address.phone,
    ].where((value) => value.trim().isNotEmpty).join('  •  ');
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0A000000),
                  blurRadius: 14,
                  offset: Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 46,
                      height: 46,
                      decoration: const BoxDecoration(
                        color: Color(0xFFF0F2FF),
                        shape: BoxShape.circle,
                      ),
                      padding: const EdgeInsets.all(11),
                      child: Image.asset(
                        CommonImages.addressIcon(address.label),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _title(),
                            style: const TextStyle(
                              color: Color(0xFF1F1F1F),
                              fontSize: Fonts.sizeBold,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (metadata.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              metadata,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF626262),
                                fontSize: Fonts.sizeRegular,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 13,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F7F8),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'address_label'.tr(),
                        style: const TextStyle(
                          color: Color(0xFF626262),
                          fontSize: Fonts.sizeRegular,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        address.address,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Color(0xFF202020),
                          fontSize: Fonts.sizeRegular,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class SelectedLocation {
  const SelectedLocation({
    required this.address,
    required this.latitude,
    required this.longitude,
    this.pincode = '',
    this.city = '',
    this.state = '',
    this.country = 'India',
    this.name = '',
    this.phone = '',
  });

  final String address;
  final double latitude;
  final double longitude;
  final String pincode;
  final String city;
  final String state;
  final String country;
  final String name;
  final String phone;
}

/// Centered note under the search field: no matches, or search unavailable.
class _SearchMessage extends StatelessWidget {
  const _SearchMessage(this.messageKey, {required this.isError});

  final String messageKey;
  final bool isError;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(
      MovezoLayout.pageHorizontalPadding,
      32,
      MovezoLayout.pageHorizontalPadding,
      0,
    ),
    child: Text(
      messageKey.tr(),
      key: const ValueKey('place-search-message'),
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: Fonts.sizeRegular,
        color: isError ? Colors.red : colorLabel,
      ),
    ),
  );
}
