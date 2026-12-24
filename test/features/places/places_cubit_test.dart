import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';
import 'package:roadway/src/features/places/domain/repository/places_repository.dart';
import 'package:roadway/src/features/places/presentation/cubit/places_cubit.dart';

const GeoPoint _medellin = GeoPoint(6.2476, -75.5658);
const GeoPoint _guatape = GeoPoint(6.2325, -75.1586);

/// About 3 km north of [_medellin].
const GeoPoint _threeKmNorth = GeoPoint(6.2746, -75.5658);

/// About 500 m north of [_medellin].
const GeoPoint _halfKmNorth = GeoPoint(6.2521, -75.5658);

Place _place(String id, {double distance = 100}) => Place(
  id: id,
  name: 'Hotel $id',
  category: PlaceCategory.lodging,
  point: _medellin,
  distance: distance,
);

class _FakePlaces implements PlacesRepository {
  final List<({PlaceCategory category, GeoPoint center, int radius})> asked =
      <({PlaceCategory category, GeoPoint center, int radius})>[];
  List<Place> places = <Place>[_place('a'), _place('b', distance: 900)];
  Object? failure;
  Completer<void>? gate;

  @override
  Future<PlaceSearch> nearby({
    required PlaceCategory category,
    required GeoPoint center,
    required int radius,
  }) async {
    asked.add((category: category, center: center, radius: radius));
    await gate?.future;
    if (failure case final Object error) throw error;
    return PlaceSearch(category: category, places: places);
  }

  @override
  Future<PlaceSearch> along({
    required PlaceCategory category,
    required String geometry,
    Duration maxDetour = const Duration(minutes: 10),
  }) => throw UnimplementedError();
}

void main() {
  late _FakePlaces repository;

  PlacesCubit cubit({
    GeoPoint? center,
    String? name,
    Future<GeoPoint?> Function()? locate,
    PlaceCategory category = PlaceCategory.lodging,
  }) => PlacesCubit(
    repository: repository,
    category: category,
    center: center,
    centerName: name,
    locate: locate ?? () async => _medellin,
  );

  setUp(() => repository = _FakePlaces());

  test('searches around the traveller with the category radius', () async {
    final PlacesCubit places = cubit();
    final List<PlacesStatus> statuses = <PlacesStatus>[];
    final StreamSubscription<PlacesState> sub = places.stream.listen(
      (PlacesState s) => statuses.add(s.status),
    );

    await places.start();
    // Let the stream deliver the last states.
    await Future<void>.delayed(Duration.zero);

    expect(
      statuses,
      containsAllInOrder(<PlacesStatus>[
        PlacesStatus.locating,
        PlacesStatus.loading,
        PlacesStatus.success,
      ]),
    );
    expect(places.state.center, _medellin);
    expect(places.state.places.map((Place p) => p.id), <String>['a', 'b']);
    expect(places.state.whereLabel, 'cerca de ti');
    expect(repository.asked.single.radius, PlaceCategory.lodging.defaultRadius);
    await sub.cancel();
    await places.close();
  });

  test('searches around a given point without asking for location', () async {
    bool located = false;
    final PlacesCubit places = cubit(
      center: _guatape,
      name: 'Guatapé',
      locate: () async {
        located = true;
        return _medellin;
      },
    );

    await places.start();

    expect(located, isFalse);
    expect(repository.asked.single.center, _guatape);
    expect(places.state.whereLabel, 'cerca de Guatapé');
    await places.close();
  });

  test('charging starts with a wider radius', () async {
    final PlacesCubit places = cubit(category: PlaceCategory.charging);
    await places.start();
    expect(repository.asked.single.radius, 25000);
    expect(repository.asked.single.category, PlaceCategory.charging);
    await places.close();
  });

  test(
    'without a position it fails with a location reason, then retries',
    () async {
      GeoPoint? position;
      final PlacesCubit places = cubit(locate: () async => position);

      await places.start();
      expect(places.state.status, PlacesStatus.failure);
      expect(places.state.failure, PlacesFailure.location);
      expect(repository.asked, isEmpty);

      position = _medellin;
      await places.retry();
      expect(places.state.status, PlacesStatus.success);
      expect(places.state.failure, isNull);
    },
  );

  test('a failing repository ends in failure, never loading', () async {
    repository.failure = const PlacesUnavailable('503');
    final PlacesCubit places = cubit();

    await places.start();

    expect(places.state.status, PlacesStatus.failure);
    expect(places.state.failure, PlacesFailure.unavailable);
    expect(places.state.places, isEmpty);

    repository.failure = null;
    await places.retry();
    expect(places.state.status, PlacesStatus.success);
    await places.close();
  });

  test('an empty answer is a success with no places', () async {
    repository.places = <Place>[];
    final PlacesCubit places = cubit();
    await places.start();
    expect(places.state.isEmpty, isTrue);
    await places.close();
  });

  test('changing the radius searches again', () async {
    final PlacesCubit places = cubit(center: _medellin);
    await places.start();
    await places.changeRadius(10000);
    expect(repository.asked.map((r) => r.radius), <int>[5000, 10000]);
    expect(places.state.radius, 10000);

    await places.changeRadius(10000);
    expect(repository.asked, hasLength(2), reason: 'same radius, no search');
    await places.close();
  });

  test('selection is kept while the place is listed', () async {
    final PlacesCubit places = cubit(center: _medellin);
    await places.start();

    places.select('b');
    expect(places.state.selected?.id, 'b');

    await places.changeRadius(10000);
    expect(places.state.selectedId, 'b');

    repository.places = <Place>[_place('c')];
    await places.changeRadius(25000);
    expect(places.state.selectedId, isNull);

    places.select('c');
    places.select(null);
    expect(places.state.selected, isNull);
    await places.close();
  });

  test('moving the map far enough offers to search there', () async {
    final PlacesCubit places = cubit(center: _medellin);
    await places.start();

    places.mapMoved(_halfKmNorth);
    expect(places.state.searchArea, isNull, reason: 'within the radius');

    places.mapMoved(_threeKmNorth);
    expect(places.state.searchArea, _threeKmNorth);

    await places.searchArea();
    expect(places.state.center, _threeKmNorth);
    expect(places.state.searchArea, isNull);
    expect(places.state.whereLabel, 'en esta zona');
    expect(repository.asked.last.center, _threeKmNorth);

    await places.searchNearMe();
    expect(places.state.center, _medellin);
    expect(places.state.whereLabel, 'cerca de ti');
    await places.close();
  });

  test('an answer to an older search is dropped', () async {
    final PlacesCubit places = cubit(center: _medellin);
    repository.gate = Completer<void>();
    final Future<void> first = places.start();
    repository.places = <Place>[_place('new')];
    final Future<void> second = places.changeRadius(10000);
    repository.gate!.complete();
    await Future.wait(<Future<void>>[first, second]);

    expect(places.state.status, PlacesStatus.success);
    expect(places.state.radius, 10000);
    expect(places.state.places.single.id, 'new');
    await places.close();
  });
}
