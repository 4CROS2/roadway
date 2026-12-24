import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';

/// A trip the traveller saved from the planner.
final class SavedTrip extends Equatable {
  const SavedTrip({
    required this.id,
    required this.origin,
    required this.destination,
    required this.kind,
    required this.departure,
    required this.route,
    required this.distance,
    required this.duration,
    required this.cost,
    required this.createdAt,
    this.returnAt,
  });

  final String id;
  final PlannerPlace origin;
  final PlannerPlace destination;
  final TripKind kind;
  final DateTime departure;

  /// Departure of the drive back, on a round trip.
  final DateTime? returnAt;

  /// Summary of the chosen outbound route.
  final String route;
  final Kilometers distance;

  /// Driving time one way, as planned.
  final Duration duration;

  /// Energy and known tolls, both ways on a round trip.
  final Money cost;
  final DateTime createdAt;

  /// When the trip is over: arriving back home, or at the destination.
  DateTime get endsAt => (returnAt ?? departure).add(duration);

  /// Still ahead, or under way, at [now].
  bool isUpcoming(DateTime now) => endsAt.isAfter(now);

  /// Under way at [now]: left, not back yet.
  bool isUnderWay(DateTime now) =>
      !departure.isAfter(now) && endsAt.isAfter(now);

  @override
  List<Object?> get props => <Object?>[
    id,
    origin,
    destination,
    kind,
    departure,
    returnAt,
    route,
    distance,
    duration,
    cost,
    createdAt,
  ];
}
