import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/trips/data/repository/roadway_api_trips_repository.dart';
import 'package:roadway/src/features/trips/domain/entity/saved_trip.dart';
import 'package:roadway/src/features/trips/domain/repository/trips_repository.dart';
import 'package:roadway/src/features/trips/presentation/cubit/trips_cubit.dart';

final DateTime now = DateTime(2026, 12, 23, 12);

SavedTrip trip(String id, DateTime departure, {DateTime? back}) => SavedTrip(
  id: id,
  origin: const PlannerPlace(
    id: 'o',
    name: 'Medellín',
    point: GeoPoint(6.24, -75.58),
  ),
  destination: const PlannerPlace(
    id: 'd',
    name: 'Guatapé',
    point: GeoPoint(6.23, -75.16),
  ),
  kind: back == null ? TripKind.oneWay : TripKind.roundTrip,
  departure: departure,
  returnAt: back,
  route: 'Autopista',
  distance: const Kilometers(82),
  duration: const Duration(hours: 2),
  cost: const Money(41200, 'COP', fractionDigits: 0),
  createdAt: now,
);

class FakeTrips implements TripsRepository {
  List<SavedTrip> trips = <SavedTrip>[];
  TripsFailure? listFailure;
  TripsFailure? deleteFailure;
  final List<String> deleted = <String>[];

  @override
  Future<List<SavedTrip>> list() async {
    if (listFailure case final TripsFailure failure) throw failure;
    return trips;
  }

  @override
  Future<void> delete(String id) async {
    deleted.add(id);
    if (deleteFailure case final TripsFailure failure) throw failure;
  }
}

void main() {
  final SavedTrip tomorrow = trip('a', now.add(const Duration(days: 1)));
  final SavedTrip lastWeek = trip('b', now.subtract(const Duration(days: 7)));
  final SavedTrip away = trip(
    'c',
    now.subtract(const Duration(days: 1)),
    back: now.add(const Duration(days: 1)),
  );

  test('loads and splits upcoming (soonest first) from past', () async {
    final FakeTrips repository = FakeTrips()
      ..trips = <SavedTrip>[tomorrow, lastWeek, away];
    final TripsCubit cubit = TripsCubit(
      repository: repository,
      clock: () => now,
    );
    await cubit.load();
    expect(cubit.state.status, TripsStatus.ready);
    expect(cubit.state.upcoming(now), <SavedTrip>[away, tomorrow]);
    expect(cubit.state.past(now), <SavedTrip>[lastWeek]);
    expect(away.isUnderWay(now), isTrue);
    await cubit.close();
  });

  test('a server without trips says so', () async {
    final TripsCubit cubit = TripsCubit(
      repository: FakeTrips()
        ..listFailure = const TripsFailure(TripsFailureReason.disabled),
    );
    await cubit.load();
    expect(cubit.state.status, TripsStatus.disabled);
    await cubit.close();
  });

  test('a failed refresh keeps the trips on screen', () async {
    final FakeTrips repository = FakeTrips()..trips = <SavedTrip>[tomorrow];
    final TripsCubit cubit = TripsCubit(repository: repository);
    await cubit.load();
    repository.listFailure = const TripsFailure(TripsFailureReason.offline);
    await cubit.load();
    expect(cubit.state.status, TripsStatus.ready);
    expect(cubit.state.trips, <SavedTrip>[tomorrow]);
    expect(cubit.state.message, contains('Sin conexión'));
    await cubit.close();
  });

  test('deleting removes at once and restores on failure', () async {
    final FakeTrips repository = FakeTrips()
      ..trips = <SavedTrip>[tomorrow, lastWeek];
    final TripsCubit cubit = TripsCubit(repository: repository);
    await cubit.load();
    await cubit.delete(tomorrow);
    expect(cubit.state.trips, <SavedTrip>[lastWeek]);
    expect(repository.deleted, <String>['a']);

    repository.deleteFailure = const TripsFailure(TripsFailureReason.offline);
    await cubit.delete(lastWeek);
    expect(cubit.state.trips, <SavedTrip>[lastWeek]);
    expect(cubit.state.message, isNotNull);
    await cubit.close();
  });

  test('reloads when the planner saves a trip', () async {
    final FakeTrips repository = FakeTrips();
    final StreamController<void> saved = StreamController<void>();
    final TripsCubit cubit = TripsCubit(
      repository: repository,
      saved: saved.stream,
    );
    await cubit.load();
    expect(cubit.state.trips, isEmpty);
    repository.trips = <SavedTrip>[tomorrow];
    saved.add(null);
    await Future<void>.delayed(Duration.zero);
    expect(cubit.state.trips, <SavedTrip>[tomorrow]);
    await cubit.close();
    await saved.close();
  });

  test('reads a trip of the API', () {
    final SavedTrip parsed = RoadwayApiTripsRepository.parse(<String, Object?>{
      'id': 't1',
      'origin': <String, Object?>{
        'name': 'Medellín',
        'point': <String, Object?>{'lat': 6.24, 'lon': -75.58},
      },
      'destination': <String, Object?>{
        'name': 'Guatapé',
        'point': <String, Object?>{'lat': 6.23, 'lon': -75.16},
      },
      'kind': 'round_trip',
      'departure': '2026-12-24T13:00:00Z',
      'return': '2026-12-26T21:00:00Z',
      'route': 'Autopista Medellín - Bogotá',
      'distance_m': 82000,
      'duration_s': 7800,
      'cost': 82400,
      'currency': 'COP',
      'created_at': '2026-12-23T17:00:00Z',
    });
    expect(parsed.kind, TripKind.roundTrip);
    expect(parsed.destination.name, 'Guatapé');
    expect(parsed.distance.value, 82);
    expect(parsed.duration, const Duration(hours: 2, minutes: 10));
    expect(parsed.cost.minorUnits, 82400);
    expect(parsed.returnAt, DateTime.utc(2026, 12, 26, 21));
  });
}
