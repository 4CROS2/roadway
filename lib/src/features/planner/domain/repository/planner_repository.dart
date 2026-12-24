import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';

/// Place search, trip planning and saved trips. Every failure is thrown as a
/// [PlannerFailure], never anything else.
abstract interface class PlannerRepository {
  /// Places in Colombia matching [query], nearer [near] first.
  Future<List<PlannerPlace>> search(String query, {GeoPoint? near});

  Future<TripPlan> plan(TripPlanRequest request);

  Future<void> save(TripDraft draft);
}

enum PlannerFailureReason {
  /// No connection, or it timed out.
  offline,

  /// The server could not answer now.
  unavailable,

  /// There is no drivable route between the places.
  noRoute,

  /// The server rejected the request ([PlannerFailure.field] says what).
  invalid,

  /// This server does not save trips.
  tripsDisabled,

  /// The traveller saved as many trips as allowed.
  limitReached,
}

final class PlannerFailure implements Exception {
  const PlannerFailure(this.reason, {this.field, this.detail = ''});

  final PlannerFailureReason reason;

  /// The rejected request field, for [PlannerFailureReason.invalid].
  final String? field;
  final String detail;

  @override
  String toString() => 'PlannerFailure(${reason.name}, $field): $detail';
}
