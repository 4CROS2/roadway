import 'dart:math' as math;

import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/location/domain/entity/street_map.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';

/// Places the vehicle where a car can be, the way a car would be there. A
/// phone inside a building, on a footway or a few metres off the road reports
/// a spot no car stands on, so:
///
/// * inside a parking lot (and not under a building), the car stays where the
///   device is, lined up with the nearest aisle;
/// * inside a building, it goes to the nearest parking aisle if one is close,
///   otherwise to the nearest drivable road;
/// * anywhere else, it goes to the nearest drivable road.
///
/// On a road the car faces the way traffic flows on its side: along a one-way
/// road; on a two-way road, the direction whose side of the road the device
/// is on (or the device's course, when driving). Stopped, it is pulled over
/// to the kerb; moving, it keeps to the outer lane.
///
/// Without map data around, the reported position is kept.
abstract final class VehicleSpotResolver {
  /// How far a parking aisle may be to win over the nearest road.
  static const double parkingReach = 80;

  /// How far an aisle may be to line the car up with it inside a lot.
  static const double aisleAlignReach = 25;

  /// Faster than this (m/s, ~11 km/h) the device's course is the heading.
  static const double movingSpeed = 3;

  /// From the kerb to the car's centre line when parked: half a car's width
  /// and a little room.
  static const double kerbClearance = 1.25;

  static VehicleSpot resolve(GeoFix fix, StreetMap map) {
    final _Plane plane = _Plane(fix.position);
    final _Xy device = plane.project(fix.position);
    final double? course = fix.speed >= movingSpeed ? fix.heading : null;

    bool inside(StreetAreaKind kind) => map.areas.any(
      (StreetArea area) =>
          area.kind == kind && _contains(plane, area.rings, device),
    );
    final bool inBuilding = inside(StreetAreaKind.building);
    final bool inParking = inside(StreetAreaKind.parking);

    final List<_Hit> hits = <_Hit>[
      for (final StreetRoad road in map.roads)
        if (_closest(plane, road, device) case final _Hit hit) hit,
    ]..sort((_Hit a, _Hit b) => a.distance.compareTo(b.distance));

    if (inParking && !inBuilding) {
      final _Hit? aisle = hits
          .where(
            (_Hit h) => h.road.isParkingAisle && h.distance <= aisleAlignReach,
          )
          .firstOrNull;
      return VehicleSpot(
        position: fix.position,
        reported: fix.position,
        kind: SpotKind.parking,
        heading:
            course ??
            (aisle == null ? null : _facing(aisle, device, course: null)),
      );
    }

    if (hits.isEmpty) {
      return VehicleSpot(
        position: fix.position,
        reported: fix.position,
        kind: SpotKind.reported,
        heading: course,
      );
    }

    final _Hit? aisle = inBuilding
        ? hits
              .where(
                (_Hit h) => h.road.isParkingAisle && h.distance <= parkingReach,
              )
              .firstOrNull
        : null;
    final _Hit target = aisle ?? hits.first;
    final double heading = _facing(target, device, course: course);
    final StreetRoad road = target.road;
    final double offset = course != null
        // Driving: the centre of the outer lane on the car's side.
        ? road.width / 2 - road.laneWidth / 2
        : math.max(0, road.width / 2 - kerbClearance);
    // The car's own side of the road: right of its heading, or left where
    // traffic keeps left.
    final double side = road.leftHandTraffic ? -1 : 1;
    final _Xy normal = _Xy.right(heading) * side;
    return VehicleSpot(
      position: plane.unproject(target.point + normal * offset),
      reported: fix.position,
      kind: aisle == null ? SpotKind.road : SpotKind.parking,
      heading: heading,
      name: road.name,
    );
  }

  /// The compass heading the car takes at [hit].
  static double _facing(_Hit hit, _Xy device, {required double? course}) {
    final double along = hit.bearing;
    if (hit.road.oneway) return along;
    final double against = (along + 180) % 360;
    if (course != null) {
      return _angle(course, along) <= 90 ? along : against;
    }
    // Which side of the centre line the device is on, seen along the line.
    final double side = (device - hit.point).dot(_Xy.right(along));
    final bool keepsRight = !hit.road.leftHandTraffic;
    // Traffic on the device's side flows with the line when that side is the
    // one cars keep to.
    return (side >= 0) == keepsRight ? along : against;
  }

  /// Smallest difference between two compass angles, 0..180.
  static double _angle(double a, double b) {
    final double d = ((a - b) % 360 + 360) % 360;
    return d > 180 ? 360 - d : d;
  }

  static _Hit? _closest(_Plane plane, StreetRoad road, _Xy device) {
    if (road.points.length < 2) return null;
    _Hit? best;
    _Xy a = plane.project(road.points.first);
    for (int i = 1; i < road.points.length; i++) {
      final _Xy b = plane.project(road.points[i]);
      final _Xy ab = b - a;
      final double length2 = ab.dot(ab);
      if (length2 > 0) {
        final double t = ((device - a).dot(ab) / length2).clamp(0.0, 1.0);
        final _Xy point = a + ab * t;
        final double distance = (device - point).length;
        if (best == null || distance < best.distance) {
          best = _Hit(
            road: road,
            point: point,
            distance: distance,
            bearing: _bearing(ab),
          );
        }
      }
      a = b;
    }
    return best;
  }

  /// Compass bearing of a direction in the plane (x east, y north).
  static double _bearing(_Xy direction) {
    final double degrees = math.atan2(direction.x, direction.y) * 180 / math.pi;
    return (degrees + 360) % 360;
  }

  /// Even-odd rule over all rings, so holes (courtyards) are outside.
  static bool _contains(_Plane plane, List<List<GeoPoint>> rings, _Xy p) {
    bool inside = false;
    for (final List<GeoPoint> ring in rings) {
      if (ring.length < 3) continue;
      _Xy j = plane.project(ring.last);
      for (final GeoPoint vertex in ring) {
        final _Xy i = plane.project(vertex);
        if ((i.y > p.y) != (j.y > p.y) &&
            p.x < (j.x - i.x) * (p.y - i.y) / (j.y - i.y) + i.x) {
          inside = !inside;
        }
        j = i;
      }
    }
    return inside;
  }
}

final class _Hit {
  const _Hit({
    required this.road,
    required this.point,
    required this.distance,
    required this.bearing,
  });

  final StreetRoad road;

  /// Closest point of the centre line, in the plane.
  final _Xy point;

  /// Metres from the device.
  final double distance;

  /// Bearing of the centre line there, in drawing order.
  final double bearing;
}

/// Metres east and north of an origin; flat enough over a few hundred metres.
extension type const _Xy._((double, double) _v) {
  const _Xy(double x, double y) : this._((x, y));

  /// Unit vector pointing to the right of a compass [bearing].
  factory _Xy.right(double bearing) {
    final double r = bearing * math.pi / 180;
    return _Xy(math.cos(r), -math.sin(r));
  }

  double get x => _v.$1;
  double get y => _v.$2;

  _Xy operator +(_Xy o) => _Xy(x + o.x, y + o.y);
  _Xy operator -(_Xy o) => _Xy(x - o.x, y - o.y);
  _Xy operator *(double k) => _Xy(x * k, y * k);
  double dot(_Xy o) => x * o.x + y * o.y;
  double get length => math.sqrt(dot(this));
}

/// An equirectangular projection around [origin], in metres.
final class _Plane {
  _Plane(this.origin)
    : _metresPerLon = 111320 * math.cos(origin.latitude * math.pi / 180);

  final GeoPoint origin;
  final double _metresPerLon;
  static const double _metresPerLat = 110574;

  _Xy project(GeoPoint p) => _Xy(
    (p.longitude - origin.longitude) * _metresPerLon,
    (p.latitude - origin.latitude) * _metresPerLat,
  );

  GeoPoint unproject(_Xy p) => GeoPoint(
    origin.latitude + p.y / _metresPerLat,
    origin.longitude + p.x / _metresPerLon,
  );
}
