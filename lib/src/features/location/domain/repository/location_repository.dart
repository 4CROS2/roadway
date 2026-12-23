import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/location/domain/entity/street_map.dart';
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
  /// Drivable roads, buildings and parking lots within about [radius]
  /// metres of [point].
  Future<StreetMap> around(GeoPoint point, {double radius = 120});
}
