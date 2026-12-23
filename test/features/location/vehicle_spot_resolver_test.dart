import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/location/domain/entity/street_map.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/location/domain/usecase/vehicle_spot_resolver.dart';

const double _lat = 6.2087;
const double _lon = -75.5685;
const double _metresPerLat = 110574;

/// A point [north] and [east] metres from the origin.
GeoPoint _at({double north = 0, double east = 0}) => GeoPoint(
  _lat + north / _metresPerLat,
  _lon + east / (111320 * math.cos(_lat * math.pi / 180)),
);

/// Metres north of the origin.
double _north(GeoPoint p) => (p.latitude - _lat) * _metresPerLat;

/// A street drawn west to east through the origin.
StreetRoad _street({
  bool oneway = false,
  bool leftHand = false,
  String type = 'street',
}) => StreetRoad(
  points: <GeoPoint>[_at(east: -150), _at(east: 150)],
  roadClass: type == 'parking_aisle' ? 'service' : 'street',
  type: type,
  oneway: oneway,
  name: 'Calle 9',
  leftHandTraffic: leftHand,
);

StreetArea _square(StreetAreaKind kind, {double north = 0, double size = 10}) =>
    StreetArea(
      kind: kind,
      rings: <List<GeoPoint>>[
        <GeoPoint>[
          _at(north: north - size, east: -size),
          _at(north: north - size, east: size),
          _at(north: north + size, east: size),
          _at(north: north + size, east: -size),
        ],
      ],
    );

void main() {
  // A two-way street: 2 lanes of 3 m, so the parked car's centre sits
  // 3 - 1.25 = 1.75 m from the centre line.
  test('on a two-way street, pulls over on the device side facing traffic', () {
    final VehicleSpot north = VehicleSpotResolver.resolve(
      GeoFix(position: _at(north: 12)),
      StreetMap(roads: <StreetRoad>[_street()]),
    );
    expect(north.kind, SpotKind.road);
    expect(north.name, 'Calle 9');
    // North of an eastward line, right-hand traffic flows west.
    expect(north.heading, closeTo(270, 0.5));
    expect(_north(north.position), closeTo(1.75, 0.05));

    final VehicleSpot south = VehicleSpotResolver.resolve(
      GeoFix(position: _at(north: -12)),
      StreetMap(roads: <StreetRoad>[_street()]),
    );
    expect(south.heading, closeTo(90, 0.5));
    expect(_north(south.position), closeTo(-1.75, 0.05));
  });

  test('on a one-way street, faces the flow and keeps to its right', () {
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      GeoFix(position: _at(north: 12)),
      StreetMap(roads: <StreetRoad>[_street(oneway: true)]),
    );
    expect(spot.heading, closeTo(90, 0.5));
    // One 3 m lane: 0.25 m right (south) of the centre line.
    expect(_north(spot.position), closeTo(-0.25, 0.05));
  });

  test('driving, follows the course and keeps to the outer lane', () {
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      GeoFix(position: _at(north: -2), speed: 12, heading: 262),
      StreetMap(roads: <StreetRoad>[_street()]),
    );
    expect(spot.heading, closeTo(270, 0.5));
    // Centre of the westbound lane, north of the line.
    expect(_north(spot.position), closeTo(1.5, 0.05));
  });

  test('where traffic keeps left, the device side flows the other way', () {
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      GeoFix(position: _at(north: 12)),
      StreetMap(roads: <StreetRoad>[_street(leftHand: true)]),
    );
    expect(spot.heading, closeTo(90, 0.5));
    expect(_north(spot.position), closeTo(1.75, 0.05));
  });

  test('from inside a building, prefers a close parking aisle', () {
    final StreetRoad aisle = StreetRoad(
      points: <GeoPoint>[_at(north: 40, east: -50), _at(north: 40, east: 50)],
      roadClass: 'service',
      type: 'parking_aisle',
    );
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      GeoFix(position: _at(north: 20)),
      StreetMap(
        roads: <StreetRoad>[_street(), aisle],
        areas: <StreetArea>[_square(StreetAreaKind.building, north: 20)],
      ),
    );
    expect(spot.kind, SpotKind.parking);
    expect(_north(spot.position), closeTo(40, 3));
  });

  test('outside buildings, the nearest road wins over an aisle', () {
    final StreetRoad aisle = StreetRoad(
      points: <GeoPoint>[_at(north: 40, east: -50), _at(north: 40, east: 50)],
      roadClass: 'service',
      type: 'parking_aisle',
    );
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      GeoFix(position: _at(north: 15)),
      StreetMap(roads: <StreetRoad>[_street(), aisle]),
    );
    expect(spot.kind, SpotKind.road);
    expect(spot.name, 'Calle 9');
  });

  test('inside a parking lot, stays put lined up with the aisle', () {
    final StreetRoad aisle = StreetRoad(
      points: <GeoPoint>[_at(north: 20, east: -30), _at(north: 20, east: 30)],
      roadClass: 'service',
      type: 'parking_aisle',
    );
    final GeoPoint device = _at(north: 25);
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      GeoFix(position: device),
      StreetMap(
        roads: <StreetRoad>[_street(), aisle],
        areas: <StreetArea>[
          _square(StreetAreaKind.parking, north: 20, size: 15),
        ],
      ),
    );
    expect(spot.kind, SpotKind.parking);
    expect(spot.position, device);
    expect(spot.heading, anyOf(closeTo(90, 0.5), closeTo(270, 0.5)));
  });

  test('without map data, keeps the reported position', () {
    final GeoPoint device = _at(north: 5);
    final VehicleSpot spot = VehicleSpotResolver.resolve(
      GeoFix(position: device),
      StreetMap.empty,
    );
    expect(spot.kind, SpotKind.reported);
    expect(spot.position, device);
  });
}
