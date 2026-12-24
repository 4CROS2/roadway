import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';

/// How far along the route the vehicle is.
final class DriveProgress extends Equatable {
  const DriveProgress({
    required this.travelled,
    required this.left,
    required this.timeLeft,
    required this.arrival,
    this.nextToll,
    this.nextTollDistance,
  });

  final Kilometers travelled;
  final Kilometers left;

  /// With traffic.
  final Duration timeLeft;
  final DateTime arrival;
  final TollCharge? nextToll;
  final Kilometers? nextTollDistance;

  @override
  List<Object?> get props => <Object?>[
    travelled,
    left,
    timeLeft,
    arrival,
    nextToll,
    nextTollDistance,
  ];
}

/// The next sign ahead on the route, close enough to warn about.
final class DriveAlert extends Equatable {
  const DriveAlert({
    required this.id,
    required this.kind,
    required this.distance,
    this.speedLimit,
  });

  final String id;
  final RoadSignKind kind;
  final Kilometers distance;
  final int? speedLimit;

  @override
  List<Object?> get props => <Object?>[id, kind, distance, speedLimit];
}
