import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';

/// A position reading from the device.
final class GeoFix extends Equatable {
  const GeoFix({
    required this.position,
    this.heading,
    this.speed = 0,
    this.accuracy = 0,
  });

  final GeoPoint position;

  /// Compass course in degrees, when the device is moving.
  final double? heading;

  /// Metres per second.
  final double speed;

  /// Radius of uncertainty, in metres.
  final double accuracy;

  @override
  List<Object?> get props => <Object?>[position, heading, speed, accuracy];
}

/// What the map knows around a point, from its vector tiles.
enum NearbyKind {
  /// A road a car can use, with its [NearbyFeature.type] (for example
  /// `parking_aisle` or `driveway` for service roads).
  road,

  /// A road a car cannot use: footways, paths, steps, pedestrian streets.
  footway,
  building,
  parking,
  other,
}

/// A map feature near a point: the closest point on it and how far it is.
final class NearbyFeature extends Equatable {
  const NearbyFeature({
    required this.kind,
    required this.closest,
    required this.distance,
    this.type,
    this.name,
  });

  final NearbyKind kind;

  /// The point of the feature closest to the query; the query point itself
  /// when inside a polygon.
  final GeoPoint closest;

  /// Metres from the query point; 0 when the point is inside the feature.
  final double distance;
  final String? type;
  final String? name;

  bool get contains => distance <= 0.5;

  @override
  List<Object?> get props => <Object?>[kind, closest, distance, type, name];
}

/// Where the vehicle stands on the map.
enum SpotKind {
  /// On the nearest drivable road.
  road,

  /// Inside a parking lot, or on its nearest aisle.
  parking,

  /// Exactly where the device is: no map data says otherwise.
  reported,
}

/// The vehicle's place on the map: the device position moved onto where a
/// car can actually be.
final class VehicleSpot extends Equatable {
  const VehicleSpot({
    required this.position,
    required this.reported,
    required this.kind,
    this.heading,
    this.name,
  });

  final GeoPoint position;

  /// What the device reported, before snapping.
  final GeoPoint reported;
  final SpotKind kind;

  /// Compass heading for the vehicle, when known.
  final double? heading;

  /// Name of the road the vehicle was placed on.
  final String? name;

  @override
  List<Object?> get props => <Object?>[position, reported, kind, heading, name];
}
