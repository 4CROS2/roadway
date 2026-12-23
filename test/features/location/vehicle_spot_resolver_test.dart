import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/location/domain/usecase/vehicle_spot_resolver.dart';

void main() {
  const GeoPoint device = GeoPoint(6.2087, -75.5685);
  const GeoFix fix = GeoFix(position: device);
  const NearbyFeature street = NearbyFeature(
    kind: NearbyKind.road,
    closest: GeoPoint(6.20896, -75.56840),
    distance: 30,
    type: 'residential',
    name: 'Calle 9',
  );
  const NearbyFeature footway = NearbyFeature(
    kind: NearbyKind.footway,
    closest: GeoPoint(6.20871, -75.56849),
    distance: 3,
  );
  const NearbyFeature aisle = NearbyFeature(
    kind: NearbyKind.road,
    closest: GeoPoint(6.20860, -75.56870),
    distance: 45,
    type: 'parking_aisle',
  );
  const NearbyFeature building = NearbyFeature(
    kind: NearbyKind.building,
    closest: device,
    distance: 0,
  );
  const NearbyFeature lot = NearbyFeature(
    kind: NearbyKind.parking,
    closest: device,
    distance: 0,
  );

  test('moves the car off a footway onto the nearest drivable road', () {
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      fix,
      const <NearbyFeature>[footway, street],
    );
    expect(spot.kind, SpotKind.road);
    expect(spot.position, street.closest);
    expect(spot.name, 'Calle 9');
    expect(spot.reported, device);
  });

  test('from inside a building, prefers a close parking aisle', () {
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      fix,
      const <NearbyFeature>[building, street, aisle],
    );
    expect(spot.kind, SpotKind.parking);
    expect(spot.position, aisle.closest);
  });

  test('outside buildings, the nearest road wins over an aisle', () {
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      fix,
      const <NearbyFeature>[street, aisle],
    );
    expect(spot.position, street.closest);
  });

  test('in an open parking lot the car stays where the device is', () {
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      fix,
      const <NearbyFeature>[lot, street],
    );
    expect(spot.kind, SpotKind.parking);
    expect(spot.position, device);
  });

  test('without map data keeps the reported position', () {
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      fix,
      const <NearbyFeature>[],
    );
    expect(spot.kind, SpotKind.reported);
    expect(spot.position, device);
  });

  test('uses the course only while moving', () {
    const GeoFix still = GeoFix(position: device, heading: 90, speed: 0.4);
    const GeoFix driving = GeoFix(position: device, heading: 90, speed: 12);
    expect(
      VehicleSpotResolver.resolve(still, const <NearbyFeature>[street]).heading,
      isNull,
    );
    expect(
      VehicleSpotResolver.resolve(driving, const <NearbyFeature>[
        street,
      ]).heading,
      90,
    );
  });
}
