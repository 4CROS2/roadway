import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';

/// Why the device position is not available.
enum LocationUnavailable { serviceOff, denied, deniedForever }

/// The device's position.
abstract interface class LocationRepository {
  /// Asks for permission if needed. Returns null when granted.
  Future<LocationUnavailable?> ensurePermission();

  /// Positions as the device moves, from the first fix on.
  Stream<GeoFix> watch();
}

/// What the map has around a point.
abstract interface class MapFeaturesRepository {
  /// Roads, buildings and parking lots within [radius] metres of [point].
  Future<List<NearbyFeature>> around(GeoPoint point, {double radius = 150});
}
