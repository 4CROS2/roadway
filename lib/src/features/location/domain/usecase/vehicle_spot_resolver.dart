import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';

/// Places the vehicle where a car can be. A phone inside a building, on a
/// footway or a few metres off the road reports a spot no car stands on, so:
///
/// * inside a parking lot (and not under a building), the car stays where the
///   device is;
/// * inside a building, it goes to the nearest parking aisle if one is close,
///   otherwise to the nearest drivable road;
/// * anywhere else, it goes to the nearest drivable road.
///
/// Without map data around, the reported position is kept.
abstract final class VehicleSpotResolver {
  /// How far a parking aisle may be to win over the nearest road.
  static const double parkingReach = 80;

  /// Faster than this (m/s, ~11 km/h) the device's course is the heading.
  static const double movingSpeed = 3;

  static VehicleSpot resolve(GeoFix fix, List<NearbyFeature> around) {
    final double? heading = fix.speed >= movingSpeed ? fix.heading : null;
    final bool inBuilding = around.any(
      (NearbyFeature f) => f.kind == NearbyKind.building && f.contains,
    );
    final bool inParking = around.any(
      (NearbyFeature f) => f.kind == NearbyKind.parking && f.contains,
    );
    if (inParking && !inBuilding) {
      return VehicleSpot(
        position: fix.position,
        reported: fix.position,
        kind: SpotKind.parking,
        heading: heading,
      );
    }

    final List<NearbyFeature> roads =
        around.where((NearbyFeature f) => f.kind == NearbyKind.road).toList()
          ..sort(
            (NearbyFeature a, NearbyFeature b) =>
                a.distance.compareTo(b.distance),
          );
    if (roads.isEmpty) {
      return VehicleSpot(
        position: fix.position,
        reported: fix.position,
        kind: SpotKind.reported,
        heading: heading,
      );
    }

    final NearbyFeature? aisle = inBuilding
        ? roads
              .where(
                (NearbyFeature f) =>
                    f.type == 'parking_aisle' && f.distance <= parkingReach,
              )
              .firstOrNull
        : null;
    final NearbyFeature target = aisle ?? roads.first;
    return VehicleSpot(
      position: target.closest,
      reported: fix.position,
      kind: aisle == null ? SpotKind.road : SpotKind.parking,
      heading: heading,
      name: target.name,
    );
  }
}
