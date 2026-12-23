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
