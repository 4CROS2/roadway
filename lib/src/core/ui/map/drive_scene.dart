import 'package:equatable/equatable.dart';
import 'package:flutter/painting.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';

/// Where the camera looks from while driving.
enum DriveCameraMode {
  /// Behind the vehicle, tilted until the horizon shows.
  horizon,

  /// Straight down (cenital).
  overhead,
}

/// Where the vehicle is and where it points, already placed on the route.
final class DrivePose extends Equatable {
  const DrivePose({
    required this.position,
    required this.heading,
    this.speed = 0,
  });

  final GeoPoint position;

  /// Compass degrees.
  final double heading;

  /// Metres per second.
  final double speed;

  @override
  List<Object?> get props => <Object?>[position, heading, speed];
}

/// A stretch of the route slower than free flow. Consecutive stretches share
/// their end points.
final class JamStretch extends Equatable {
  const JamStretch({required this.points, required this.level});

  final List<GeoPoint> points;
  final JamLevel level;

  @override
  List<Object?> get props => <Object?>[points, level];
}

/// A 3D sign standing beside the road.
final class DriveSign extends Equatable {
  const DriveSign({
    required this.id,
    required this.kind,
    required this.point,
    this.speedLimit,
  });

  final String id;
  final RoadSignKind kind;
  final GeoPoint point;

  /// km/h, for a speed camera whose limit is known.
  final int? speedLimit;

  @override
  List<Object?> get props => <Object?>[id, kind, point, speedLimit];
}

/// A toll station: a 3D booth with its price floating above.
final class DriveToll extends Equatable {
  const DriveToll({
    required this.id,
    required this.name,
    required this.point,
    required this.heading,
    required this.price,
  });

  final String id;
  final String name;
  final GeoPoint point;

  /// Compass degrees traffic crosses it in.
  final double heading;

  /// Already formatted ("$12.900", or "Sin tarifa").
  final String price;

  @override
  List<Object?> get props => <Object?>[id, name, point, heading, price];
}

/// The weather at a point of the route, as a short label ("24° Lluvia").
final class DriveWeatherPin extends Equatable {
  const DriveWeatherPin({
    required this.id,
    required this.point,
    required this.label,
  });

  final String id;
  final GeoPoint point;
  final String label;

  @override
  List<Object?> get props => <Object?>[id, point, label];
}

enum DrivePrecipitation { none, rain, snow }

/// Everything drawn on the driving map except the vehicle's pose, which
/// changes far more often.
final class DriveScene extends Equatable {
  const DriveScene({
    required this.route,
    this.jams = const <JamStretch>[],
    this.signs = const <DriveSign>[],
    this.tolls = const <DriveToll>[],
    this.weather = const <DriveWeatherPin>[],
    this.precipitation = DrivePrecipitation.none,
    this.precipitationIntensity = 0,
  });

  final List<GeoPoint> route;
  final List<JamStretch> jams;
  final List<DriveSign> signs;
  final List<DriveToll> tolls;
  final List<DriveWeatherPin> weather;

  /// What falls around the vehicle now.
  final DrivePrecipitation precipitation;

  /// 0..1.
  final double precipitationIntensity;

  @override
  List<Object?> get props => <Object?>[
    route,
    jams,
    signs,
    tolls,
    weather,
    precipitation,
    precipitationIntensity,
  ];
}

/// Colors of the driving map, from the theme.
final class DriveMapColors extends Equatable {
  const DriveMapColors({
    required this.route,
    required this.casing,
    required this.moderate,
    required this.heavy,
    required this.severe,
    required this.label,
    required this.labelHalo,
    required this.sky,
    required this.skyHigh,
    required this.space,
  });

  final Color route;
  final Color casing;
  final Color moderate;

  /// Heavy and severe traffic: reds.
  final Color heavy;
  final Color severe;
  final Color label;
  final Color labelHalo;

  /// The sky at the horizon, above it, and beyond.
  final Color sky;
  final Color skyHigh;
  final Color space;

  @override
  List<Object?> get props => <Object?>[
    route,
    casing,
    moderate,
    heavy,
    severe,
    label,
    labelHalo,
    sky,
    skyHigh,
    space,
  ];
}
