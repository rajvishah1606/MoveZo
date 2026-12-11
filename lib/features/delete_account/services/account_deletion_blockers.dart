import '../../../core/constants/api_endpoints.dart';
import '../../order/model/order_reference.dart';
import '../../../core/services/api_service.dart';
import '../../order/provider/orders_provider.dart';
import '../../order/rebook/open_search_check.dart';

enum DeletionBlockerType { trip, driverSearch, shifting }

/// A booking in progress, which stops the account from being deleted.
class DeletionBlocker {
  const DeletionBlocker(this.type, [this.reference = '']);

  final DeletionBlockerType type;
  final String reference;
}

/// Looks for bookings in progress. Pending refunds and amounts owed have no
/// customer API, so MoveZo checks those when it reviews the request.
class AccountDeletionBlockers {
  AccountDeletionBlockers({ApiService? apiService})
    : _apiService = apiService ?? ApiService();

  final ApiService _apiService;

  /// Shifting statuses from confirmation until the move ends. Drafts and
  /// abandoned quotes do not block deletion.
  static const _runningShifting = {
    'booked',
    'confirmed',
    'scheduled',
    'queued',
    'searching_driver',
    'assigned',
    'driver_assigned',
    'driver_arriving',
    'arriving_pickup',
    'arrived',
    'at_pickup',
    'loading',
    'picked_up',
    'in_progress',
    'in_transit',
    'at_stop',
    'reached_destination',
    'arrived_at_drop',
    'at_drop',
    'unloading',
  };

  /// Throws when the trips or shifting bookings cannot be read: deletion must
  /// not continue on an unknown answer.
  Future<List<DeletionBlocker>> check() async {
    final results = await Future.wait([_trips(), _shifting()]);
    final blockers = [...results[0], ...results[1]];
    // Covers a booking that has no trip yet (best effort, never throws).
    if (await hasOpenDriverSearch(apiService: _apiService)) {
      blockers.add(const DeletionBlocker(DeletionBlockerType.driverSearch));
    }
    return blockers;
  }

  /// The active trip, plus running (e.g. scheduled) trips listed in history.
  Future<List<DeletionBlocker>> _trips() async {
    final trips = <ShipmentOrder>[];
    try {
      final response = await _apiService.get(
        ApiEndpoints.activeTrip,
        requiresAuth: true,
      );
      final active = _activeTrip(response);
      if (active != null) {
        trips.add(ShipmentOrder.fromJson(active, isActive: true));
      }
    } on ApiException catch (error) {
      if (error.statusCode != 404) rethrow;
    }
    final history = await _apiService.get(
      ApiEndpoints.tripHistory(),
      requiresAuth: true,
    );
    trips.addAll(_list(history).map(ShipmentOrder.fromJson));

    final references = <String>{
      for (final trip in trips)
        if (trip.status == OrderStatus.inTransit) trip.id,
    };
    return [
      for (final reference in references)
        DeletionBlocker(DeletionBlockerType.trip, reference),
    ];
  }

  Future<List<DeletionBlocker>> _shifting() async {
    final response = await _apiService.get(
      ApiEndpoints.myShiftingBookings,
      requiresAuth: true,
    );
    return [
      for (final booking in _list(response))
        if (_runningShifting.contains(
          '${booking['status']}'.trim().toLowerCase().replaceAll(
            RegExp(r'[\s-]+'),
            '_',
          ),
        ))
          DeletionBlocker(
            DeletionBlockerType.shifting,
            orderReferenceIn(booking) ?? '',
          ),
    ];
  }

  /// `{status: true, data: null}` means there is no active trip.
  static Map<String, dynamic>? _activeTrip(Object? value) {
    if (value is! Map) return null;
    for (final key in const ['activeTrip', 'trip', 'data', 'result']) {
      if (value.containsKey(key)) return _activeTrip(value[key]);
    }
    final hasId = ['id', '_id', 'tripId'].any((key) => value[key] != null);
    return hasId ? Map<String, dynamic>.from(value) : null;
  }

  static List<Map<String, dynamic>> _list(Object? value) {
    if (value is List) {
      return [
        for (final item in value)
          if (item is Map) Map<String, dynamic>.from(item),
      ];
    }
    if (value is Map) {
      for (final key in const [
        'data',
        'trips',
        'bookings',
        'items',
        'history',
        'results',
      ]) {
        if (value[key] != null) return _list(value[key]);
      }
    }
    return const [];
  }
}
