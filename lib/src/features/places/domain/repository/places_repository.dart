import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';

/// Finds places of a category to stop at.
abstract interface class PlacesRepository {
  /// Places within [radius] metres of [center], the closest first.
  ///
  /// Throws [PlacesUnavailable] when they cannot be fetched.
  Future<PlaceSearch> nearby({
    required PlaceCategory category,
    required GeoPoint center,
    required int radius,
  });

  /// Places reachable from a route ([geometry], polyline6) with at most
  /// [maxDetour] of detour, in the order they are reached.
  ///
  /// Throws [PlacesUnavailable] when they cannot be fetched.
  Future<PlaceSearch> along({
    required PlaceCategory category,
    required String geometry,
    Duration maxDetour = const Duration(minutes: 10),
  });
}

/// The places could not be fetched (no connection, no session, the API or
/// its provider failed).
final class PlacesUnavailable implements Exception {
  const PlacesUnavailable(this.reason);

  final String reason;

  @override
  String toString() => 'PlacesUnavailable: $reason';
}
