import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

enum TripKind {
  oneWay,
  roundTrip;

  String get label => switch (this) {
    oneWay => 'Solo ida',
    roundTrip => 'Ida y vuelta',
  };
}

/// What the planner asks the API to plan.
final class TripPlanRequest extends Equatable {
  const TripPlanRequest({
    required this.origin,
    required this.destination,
    required this.vehicle,
    this.departure,
    this.returnAt,
  });

  final PlannerPlace origin;
  final PlannerPlace destination;
  final Vehicle vehicle;

  /// Null leaves now.
  final DateTime? departure;

  /// Set on a round trip.
  final DateTime? returnAt;

  @override
  List<Object?> get props => <Object?>[
    origin,
    destination,
    vehicle,
    departure,
    returnAt,
  ];
}

/// A planned trip the traveller keeps, with the route they chose.
final class TripDraft extends Equatable {
  const TripDraft({
    required this.origin,
    required this.destination,
    required this.kind,
    required this.departure,
    required this.route,
    required this.distance,
    required this.duration,
    required this.cost,
    this.returnAt,
  });

  final PlannerPlace origin;
  final PlannerPlace destination;
  final TripKind kind;
  final DateTime departure;
  final DateTime? returnAt;

  /// Summary of the chosen outbound route.
  final String route;
  final Kilometers distance;
  final Duration duration;

  /// Energy and known tolls, both ways on a round trip.
  final Money cost;

  @override
  List<Object?> get props => <Object?>[
    origin,
    destination,
    kind,
    departure,
    returnAt,
    route,
    distance,
    duration,
    cost,
  ];
}
