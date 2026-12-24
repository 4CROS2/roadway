import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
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
  late FakeTrips repository;

  setUp(() => repository = FakeTrips());

  blocTest<TripsCubit, TripsState>(
    'loads and splits upcoming (soonest first) from past',
    setUp: () => repository.trips = <SavedTrip>[tomorrow, lastWeek, away],
    build: () => TripsCubit(repository: repository),
    act: (TripsCubit cubit) => cubit.load(),
    expect: () => <TripsState>[
      const TripsState(),
      TripsState(
        status: TripsStatus.ready,
        trips: <SavedTrip>[tomorrow, lastWeek, away],
      ),
    ],
    verify: (TripsCubit cubit) {
      expect(cubit.state.upcoming(now), <SavedTrip>[away, tomorrow]);
      expect(cubit.state.past(now), <SavedTrip>[lastWeek]);
      expect(away.isUnderWay(now), isTrue);
    },
  );

  blocTest<TripsCubit, TripsState>(
    'a server without trips says so',
    setUp: () => repository.listFailure = const TripsFailure(
      TripsFailureReason.disabled,
    ),
    build: () => TripsCubit(repository: repository),
    act: (TripsCubit cubit) => cubit.load(),
    expect: () => const <TripsState>[
      TripsState(),
      TripsState(
        status: TripsStatus.disabled,
        message: 'Guardar viajes aún no está disponible en este servidor.',
      ),
    ],
  );

  blocTest<TripsCubit, TripsState>(
    'a failed refresh keeps the trips on screen',
    setUp: () => repository.trips = <SavedTrip>[tomorrow],
    build: () => TripsCubit(repository: repository),
    seed: () =>
        TripsState(status: TripsStatus.ready, trips: <SavedTrip>[tomorrow]),
    act: (TripsCubit cubit) {
      repository.listFailure = const TripsFailure(TripsFailureReason.offline);
      return cubit.load();
    },
    expect: () => <TripsState>[
      TripsState(
        status: TripsStatus.ready,
        trips: <SavedTrip>[tomorrow],
        refreshing: true,
      ),
      TripsState(
        status: TripsStatus.ready,
        trips: <SavedTrip>[tomorrow],
        message: 'Sin conexión. Revisa tu internet e inténtalo de nuevo.',
      ),
    ],
  );

  blocTest<TripsCubit, TripsState>(
    'deleting removes the trip at once',
    build: () => TripsCubit(repository: repository),
    seed: () => TripsState(
      status: TripsStatus.ready,
      trips: <SavedTrip>[tomorrow, lastWeek],
    ),
    act: (TripsCubit cubit) => cubit.delete(tomorrow),
    expect: () => <TripsState>[
      TripsState(status: TripsStatus.ready, trips: <SavedTrip>[lastWeek]),
    ],
    verify: (_) => expect(repository.deleted, <String>['a']),
  );

  blocTest<TripsCubit, TripsState>(
    'a refused delete puts the trip back',
    setUp: () => repository.deleteFailure = const TripsFailure(
      TripsFailureReason.offline,
    ),
    build: () => TripsCubit(repository: repository),
    seed: () =>
        TripsState(status: TripsStatus.ready, trips: <SavedTrip>[lastWeek]),
    act: (TripsCubit cubit) => cubit.delete(lastWeek),
    expect: () => <TripsState>[
      const TripsState(status: TripsStatus.ready),
      TripsState(
        status: TripsStatus.ready,
        trips: <SavedTrip>[lastWeek],
        message: 'Sin conexión. Revisa tu internet e inténtalo de nuevo.',
      ),
    ],
  );

  late StreamController<void> saved;
  blocTest<TripsCubit, TripsState>(
    'reloads when the planner saves a trip',
    setUp: () => saved = StreamController<void>(),
    tearDown: () => saved.close(),
    build: () => TripsCubit(repository: repository, saved: saved.stream),
    seed: () => const TripsState(status: TripsStatus.ready),
    act: (TripsCubit cubit) {
      repository.trips = <SavedTrip>[tomorrow];
      saved.add(null);
    },
    expect: () => <TripsState>[
      const TripsState(status: TripsStatus.ready, refreshing: true),
      TripsState(status: TripsStatus.ready, trips: <SavedTrip>[tomorrow]),
    ],
  );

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
