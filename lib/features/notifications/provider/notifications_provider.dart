import 'package:flutter/foundation.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_error_message.dart';
import '../../../core/services/api_service.dart';
import '../../../core/utils/app_logger.dart';
import '../model/app_notification.dart';

/// My Notifications list: paged `GET /notifications`, a client-side
/// category filter (the API has no type filter), and mark-as-read.
class NotificationsProvider extends ChangeNotifier {
  NotificationsProvider({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  static const int pageSize = 20;

  final ApiService _apiService;

  final List<AppNotification> _items = [];
  NotificationCategory? _filter;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  int _page = 0;
  String? _errorMessage;

  /// `meta.unread` from the last page load: unread across every page, not
  /// only the loaded ones. Null when the server did not send it.
  int? _serverUnread;
  bool _isMarkingAll = false;

  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMore => _hasMore;
  String? get errorMessage => _errorMessage;

  /// Selected tab; null is "All".
  NotificationCategory? get filter => _filter;

  List<AppNotification> get notifications => _filter == null
      ? List.unmodifiable(_items)
      : _items.where((n) => n.category == _filter).toList(growable: false);

  bool get isMarkingAll => _isMarkingAll;

  /// Unread notifications for the customer (server total when known).
  int get unreadCount => _serverUnread ?? _items.where((n) => !n.isRead).length;

  void setFilter(NotificationCategory? value) {
    if (_filter == value) return;
    _filter = value;
    notifyListeners();
  }

  /// Loads the first page, replacing what is shown.
  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    try {
      final page = await _fetch(1);
      _items
        ..clear()
        ..addAll(page.items);
      _page = 1;
      _hasMore = page.hasMore;
      _serverUnread = page.unread;
    } catch (error) {
      _errorMessage = userFacingError(error);
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore || _page == 0) return;
    _isLoadingMore = true;
    notifyListeners();
    try {
      final page = await _fetch(_page + 1);
      final known = _items.map((n) => n.id).toSet();
      _items.addAll(
        page.items.where((n) => n.id.isEmpty || !known.contains(n.id)),
      );
      _page++;
      _hasMore = page.hasMore;
      _serverUnread = page.unread ?? _serverUnread;
    } catch (error) {
      AppLogger.debug('Unable to load more notifications: $error');
    } finally {
      _isLoadingMore = false;
      notifyListeners();
    }
  }

  /// Marks [notification] read locally at once, then on the server. The
  /// local state is kept if the call fails; the next load corrects it.
  Future<void> markRead(AppNotification notification) async {
    if (notification.isRead || notification.id.isEmpty) return;
    final index = _items.indexWhere((n) => n.id == notification.id);
    if (index == -1) return;
    _items[index] = _items[index].copyWith(isRead: true);
    final unread = _serverUnread;
    if (unread != null && unread > 0) _serverUnread = unread - 1;
    notifyListeners();
    try {
      await _apiService.post(ApiEndpoints.markNotificationsRead, {
        'notificationIds': [notification.id],
      }, requiresAuth: true);
    } catch (error) {
      AppLogger.debug('Unable to mark notification read: $error');
    }
  }

  /// `POST /notifications/read {all: true}`; on success every row (loaded or
  /// not) is read. Returns false and leaves the list unchanged on failure.
  Future<bool> markAllRead() async {
    if (_isMarkingAll || unreadCount == 0) return true;
    _isMarkingAll = true;
    notifyListeners();
    try {
      await _apiService.post(ApiEndpoints.markNotificationsRead, {
        'all': true,
      }, requiresAuth: true);
      for (var i = 0; i < _items.length; i++) {
        if (!_items[i].isRead) _items[i] = _items[i].copyWith(isRead: true);
      }
      _serverUnread = 0;
      return true;
    } catch (error) {
      AppLogger.debug('Unable to mark all notifications read: $error');
      return false;
    } finally {
      _isMarkingAll = false;
      notifyListeners();
    }
  }

  /// One page: `{data: {notifications: [...]}, meta: {total, unread, page,
  /// limit, pageCount}}`. Without `meta`, a full page means more may follow.
  Future<({List<AppNotification> items, bool hasMore, int? unread})> _fetch(
    int page,
  ) async {
    final uri = Uri.parse(
      ApiEndpoints.notifications,
    ).replace(queryParameters: {'page': '$page', 'limit': '$pageSize'});
    final response = await _apiService.get(uri.toString(), requiresAuth: true);
    final items = _list(response)
        .whereType<Map>()
        .map((e) => AppNotification.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    final meta = response is Map && response['meta'] is Map
        ? response['meta'] as Map
        : const {};
    int? number(Object? value) =>
        value is num ? value.toInt() : int.tryParse('${value ?? ''}');
    final pageCount = number(meta['pageCount']);
    return (
      items: items,
      hasMore: pageCount != null ? page < pageCount : items.length >= pageSize,
      unread: number(meta['unread']),
    );
  }

  /// Finds the notification array in `{data: [...]}`,
  /// `{data: {items|notifications|rows|data: [...]}}` or a bare list.
  static List _list(Object? response) {
    if (response is List) return response;
    if (response is! Map) return const [];
    for (final key in const ['items', 'notifications', 'rows', 'results']) {
      if (response[key] is List) return response[key] as List;
    }
    final data = response['data'];
    if (data is List) return data;
    if (data is Map) return _list(data);
    return const [];
  }
}
