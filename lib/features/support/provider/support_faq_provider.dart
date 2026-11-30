import 'package:flutter/foundation.dart';

import '../../../core/constants/api_endpoints.dart';
import '../../../core/services/api_error_message.dart';
import '../../../core/services/api_service.dart';
import '../model/support_faq.dart';

/// Public customer FAQ list (`GET /api/v2/faqs`).
class SupportFaqProvider extends ChangeNotifier {
  SupportFaqProvider({ApiService? apiService})
    : _api = apiService ?? ApiService();

  static const pageSize = 20;

  final ApiService _api;
  final List<SupportFaq> _items = [];
  int _page = 1;
  bool _hasMore = true;
  bool _isLoading = false;
  bool _isLoadingMore = false;
  String? _error;
  String _search = '';
  int _generation = 0;

  List<SupportFaq> get items => List.unmodifiable(_items);
  bool get hasMore => _hasMore;
  bool get isLoading => _isLoading;
  bool get isLoadingMore => _isLoadingMore;
  String? get error => _error;
  String get search => _search;

  Future<void> load({String search = ''}) async {
    final generation = ++_generation;
    _search = search.trim();
    _page = 1;
    _hasMore = true;
    _isLoading = true;
    _error = null;
    notifyListeners();
    try {
      final result = await _fetch(1, _search);
      if (generation != _generation) return;
      _items
        ..clear()
        ..addAll(result.items);
      _hasMore = result.hasMore;
    } on ApiException catch (error) {
      if (generation == _generation) _error = error.message;
    } catch (error) {
      if (generation == _generation) _error = userFacingError(error);
    } finally {
      if (generation == _generation) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (_isLoading || _isLoadingMore || !_hasMore) return;
    final generation = _generation;
    _isLoadingMore = true;
    _error = null;
    notifyListeners();
    try {
      final nextPage = _page + 1;
      final result = await _fetch(nextPage, _search);
      if (generation != _generation) return;
      final ids = _items.map((faq) => faq.id).toSet();
      _items.addAll(result.items.where((faq) => ids.add(faq.id)));
      _page = nextPage;
      _hasMore = result.hasMore;
    } on ApiException catch (error) {
      if (generation == _generation) _error = error.message;
    } catch (error) {
      if (generation == _generation) _error = userFacingError(error);
    } finally {
      if (generation == _generation) {
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<_FaqPage> _fetch(int page, String search) async {
    final uri = Uri.parse(ApiEndpoints.faqs).replace(
      queryParameters: {
        'page': '$page',
        'limit': '$pageSize',
        if (search.isNotEmpty) 'search': search,
      },
    );
    final response = await _api.get(uri.toString());
    final root = response is Map ? response : const {};
    final data = root['data'];
    final rawItems = data is List
        ? data
        : data is Map && data['items'] is List
        ? data['items'] as List
        : const [];
    final items = [
      for (final item in rawItems)
        if (item is Map) SupportFaq.fromJson(Map<String, dynamic>.from(item)),
    ].where((faq) => faq.id > 0 && faq.question.isNotEmpty).toList();
    final meta = root['meta'] is Map ? root['meta'] as Map : const {};
    final pageCount = int.tryParse('${meta['pageCount'] ?? ''}');
    final total = int.tryParse('${meta['total'] ?? ''}');
    final hasMore = pageCount != null
        ? page < pageCount
        : total != null
        ? page * pageSize < total
        : items.length == pageSize;
    return _FaqPage(items, hasMore);
  }
}

class _FaqPage {
  const _FaqPage(this.items, this.hasMore);

  final List<SupportFaq> items;
  final bool hasMore;
}
