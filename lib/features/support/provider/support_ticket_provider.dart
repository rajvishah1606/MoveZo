import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_error_message.dart';
import '../../../core/services/api_service.dart';
import '../model/support_ticket.dart';

/// Customer support tickets (`/api/v2/support/tickets`, bearer token):
/// create with photos, list with an optional status filter, detail, and
/// protected attachment bytes.
class SupportTicketProvider extends ChangeNotifier {
  SupportTicketProvider({ApiService? apiService})
    : _api = apiService ?? ApiService();

  static const pageSize = 20;

  final ApiService _api;

  // Create.
  bool _isSubmitting = false;
  String? _submitError;
  SupportTicket? _lastCreated;
  int? _firstResponseSlaHours;

  bool get isSubmitting => _isSubmitting;
  String? get submitError => _submitError;
  SupportTicket? get lastCreated => _lastCreated;

  /// `meta.firstResponseSlaHours` from the last create (default 4 on the
  /// backend).
  int? get firstResponseSlaHours => _firstResponseSlaHours;

  // List.
  final List<SupportTicket> _tickets = [];
  SupportTicketStatus? _filter;
  int _page = 1;
  bool _hasMore = true;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasLoaded = false;
  String? _listError;
  int _listGeneration = 0;
  int? _openCount;

  List<SupportTicket> get tickets => List.unmodifiable(_tickets);
  SupportTicketStatus? get filter => _filter;
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasLoaded => _hasLoaded;
  String? get listError => _listError;

  /// Open tickets, for the hub's "N Open" label; null until loaded.
  int? get openCount => _openCount;

  Future<bool> create({
    required String category,
    required String issueType,
    required String description,
    String? orderReference,
    List<XFile> files = const [],
  }) async {
    if (_isSubmitting) return false;
    _isSubmitting = true;
    _submitError = null;
    _lastCreated = null;
    notifyListeners();
    try {
      final response = await _api.multipartPost(
        ApiEndpoints.supportTickets,
        fields: {
          'category': category,
          'issueType': issueType,
          if (orderReference != null && orderReference.trim().isNotEmpty)
            'orderReference': orderReference.trim(),
          'description': description.trim(),
        },
        fileArrays: {
          if (files.isNotEmpty)
            'files': files.map((file) => file.path).toList(growable: false),
        },
        requiresAuth: true,
      );
      final root = response is Map
          ? Map<String, dynamic>.from(response)
          : <String, dynamic>{};
      _lastCreated = SupportTicket.fromJson(root);
      final meta = root['meta'];
      _firstResponseSlaHours = meta is Map
          ? int.tryParse('${meta['firstResponseSlaHours'] ?? ''}')
          : null;
      // A new ticket is open: keep the hub count and list current.
      if (_openCount != null) _openCount = _openCount! + 1;
      _hasLoaded = false;
      return true;
    } on ApiException catch (error) {
      _submitError = error.message;
      return false;
    } catch (error) {
      _submitError = userFacingError(error);
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Loads page one for [status] (null = all), replacing the list.
  Future<void> loadTickets({SupportTicketStatus? status}) async {
    final generation = ++_listGeneration;
    _filter = status;
    _isLoading = true;
    _listError = null;
    _page = 1;
    notifyListeners();
    try {
      final (items, more) = await _fetchPage(1, status);
      if (generation != _listGeneration) return;
      _tickets
        ..clear()
        ..addAll(items);
      _hasMore = more;
      _hasLoaded = true;
    } on ApiException catch (error) {
      if (generation == _listGeneration) _listError = error.message;
    } catch (error) {
      if (generation == _listGeneration) _listError = userFacingError(error);
    } finally {
      if (generation == _listGeneration) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;
    final generation = _listGeneration;
    _isLoadingMore = true;
    _listError = null;
    notifyListeners();
    try {
      final (items, more) = await _fetchPage(_page + 1, _filter);
      if (generation != _listGeneration) return;
      final known = _tickets.map((ticket) => ticket.id).toSet();
      _tickets.addAll(items.where((ticket) => known.add(ticket.id)));
      _page++;
      _hasMore = more;
    } on ApiException catch (error) {
      if (generation == _listGeneration) _listError = error.message;
    } catch (error) {
      if (generation == _listGeneration) _listError = userFacingError(error);
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  /// Counts open tickets for the hub (ignores errors; the label just hides).
  Future<void> loadOpenCount() async {
    try {
      final response = await _api.get(
        '${ApiEndpoints.supportTickets}?page=1&limit=$pageSize'
        '&status=${SupportTicketStatus.open.apiValue}',
        requiresAuth: true,
      );
      final (items, _) = _parsePage(response, 1);
      _openCount = _total(response) ?? items.length;
      notifyListeners();
    } catch (_) {
      // Optional label.
    }
  }

  /// Current ticket state and customer-visible history. Throws
  /// [ApiException] (404 when missing or not the customer's).
  Future<SupportTicket> fetchTicket(String ticketId) async {
    final response = await _api.get(
      ApiEndpoints.supportTicket(ticketId),
      requiresAuth: true,
    );
    final root = response is Map
        ? Map<String, dynamic>.from(response)
        : <String, dynamic>{};
    final known = [
      ..._tickets,
      if (_lastCreated != null) _lastCreated!,
    ].where((t) => t.id == ticketId);
    final ticket = SupportTicket.fromJson(
      root,
    ).mergedOver(known.isEmpty ? null : known.first);
    final index = _tickets.indexWhere((t) => t.id == ticketId);
    if (index >= 0) {
      _tickets[index] = ticket;
      notifyListeners();
    }
    return ticket;
  }

  /// Protected attachment image bytes (bearer token required).
  Future<Uint8List> attachmentBytes(String path) => _api.getBytes(
    ApiEndpoints.supportAttachmentUrl(path),
    requiresAuth: true,
    accept: 'image/*',
  );

  Future<(List<SupportTicket>, bool)> _fetchPage(
    int page,
    SupportTicketStatus? status,
  ) async {
    final response = await _api.get(
      '${ApiEndpoints.supportTickets}?page=$page&limit=$pageSize'
      '${status == null ? '' : '&status=${status.apiValue}'}',
      requiresAuth: true,
    );
    return _parsePage(response, page);
  }

  (List<SupportTicket>, bool) _parsePage(dynamic response, int page) {
    final root = response is Map ? response : const {};
    final data = root['data'];
    final list = data is List
        ? data
        : data is Map && data['items'] is List
        ? data['items'] as List
        : data is Map && data['tickets'] is List
        ? data['tickets'] as List
        : const [];
    final items = [
      for (final item in list)
        if (item is Map)
          SupportTicket.fromJson(Map<String, dynamic>.from(item)),
    ].where((ticket) => ticket.id.isNotEmpty).toList();
    final meta = root['meta'] is Map ? root['meta'] as Map : const {};
    final pageCount = int.tryParse(
      '${meta['pageCount'] ?? meta['totalPages'] ?? meta['lastPage'] ?? ''}',
    );
    final more = pageCount != null
        ? page < pageCount
        : items.length >= pageSize;
    return (items, more);
  }

  int? _total(dynamic response) {
    final root = response is Map ? response : const {};
    final meta = root['meta'] is Map ? root['meta'] as Map : const {};
    return int.tryParse(
      '${meta['total'] ?? meta['totalItems'] ?? meta['itemCount'] ?? meta['count'] ?? ''}',
    );
  }
}
