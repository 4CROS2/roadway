import 'dart:async';

import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

const PlannerPlace medellin = PlannerPlace(
  id: 'mde',
  name: 'Medellín',
  area: 'Antioquia',
  point: GeoPoint(6.2442, -75.5812),
);

const PlannerPlace guatape = PlannerPlace(
  id: 'gtp',
  name: 'Guatapé',
  area: 'Antioquia',
  point: GeoPoint(6.2330, -75.1580),
);

const Vehicle qashqai = Vehicle(
  make: 'Nissan',
  model: 'Qashqai',
  year: 2022,
  energy: EnergySource.gasoline,
  range: Kilometers(858),
  capacity: 55,
  efficiency: 15.6,
  paintArgb: 0xFF1D3F8F,
);

RouteOption option({int cost = 50000, bool fastest = false}) => RouteOption(
  summary: 'Autopista Medellín - Bogotá',
  path: const <GeoPoint>[GeoPoint(6.24, -75.58), GeoPoint(6.23, -75.15)],
  distance: const Kilometers(79),
  duration: const Duration(hours: 2),
  delay: const Duration(minutes: 10),
  traffic: TrafficLevel.moderate,
  arrival: DateTime.utc(2026, 12, 24, 15),
  energy: EnergyUse(
    amount: 5.1,
    unit: 'L',
    cost: Money.units(21600, 'COP', fractionDigits: 0),
    stops: 0,
  ),
  tolls: const <TollCharge>[],
  tollsTotal: Money.units(0, 'COP', fractionDigits: 0),
  tollsUnpriced: 0,
  cost: Money.units(cost, 'COP', fractionDigits: 0),
  fastest: fastest,
);

TripPlan tripPlan({bool roundTrip = false}) => TripPlan(
  outbound: LegPlan(
    origin: medellin.point,
    destination: guatape.point,
    departure: DateTime.utc(2026, 12, 24, 13),
    options: <RouteOption>[option(fastest: true), option(cost: 42000)],
  ),
  inbound: roundTrip
      ? LegPlan(
          origin: guatape.point,
          destination: medellin.point,
          departure: DateTime.utc(2026, 12, 26, 21),
          options: <RouteOption>[option(cost: 48000)],
        )
      : null,
  currency: 'COP',
);

final class FakePlannerRepository implements PlannerRepository {
  final List<TripPlanRequest> planned = <TripPlanRequest>[];
  final List<TripDraft> saved = <TripDraft>[];
  final List<String> searched = <String>[];

  /// Answers to plan(); a [PlannerFailure] is thrown.
  Object planAnswer = tripPlan();
  Object? saveFailure;
  Object searchAnswer = <PlannerPlace>[guatape];

  /// When set, plan() waits for it.
  Completer<void>? gate;

  @override
  Future<TripPlan> plan(TripPlanRequest request) async {
    planned.add(request);
    await gate?.future;
    final Object answer = planAnswer;
    if (answer is PlannerFailure) throw answer;
    return answer as TripPlan;
  }

  @override
  Future<void> save(TripDraft draft) async {
    if (saveFailure case final PlannerFailure failure) throw failure;
    saved.add(draft);
  }

  @override
  Future<List<PlannerPlace>> search(String query, {GeoPoint? near}) async {
    searched.add(query);
    final Object answer = searchAnswer;
    if (answer is PlannerFailure) throw answer;
    return answer as List<PlannerPlace>;
  }
}
