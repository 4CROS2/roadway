import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';
import 'package:roadway/src/features/planner/presentation/cubit/place_search_cubit.dart';

import 'planner_fakes.dart';

PlaceSearchCubit cubit(FakePlannerRepository repository) {
  final PlaceSearchCubit search = PlaceSearchCubit(
    repository: repository,
    debounce: const Duration(milliseconds: 20),
  );
  addTearDown(search.close);
  return search;
}

Future<void> settle() => Future<void>.delayed(const Duration(milliseconds: 60));

void main() {
  test('waits for a pause and searches only the last text', () async {
    final FakePlannerRepository repository = FakePlannerRepository();
    final PlaceSearchCubit search = cubit(repository)
      ..changed('gu')
      ..changed('guat')
      ..changed('guatape ');

    expect(search.state.status, PlaceSearchStatus.loading);
    await settle();

    expect(repository.searched, <String>['guatape']);
    expect(search.state.status, PlaceSearchStatus.loaded);
    expect(search.state.results, <Object>[guatape]);
  });

  test('short text clears the results without searching', () async {
    final FakePlannerRepository repository = FakePlannerRepository();
    final PlaceSearchCubit search = cubit(repository)..changed('guatape');
    await settle();

    search.changed('g');
    await settle();

    expect(repository.searched, hasLength(1));
    expect(search.state.status, PlaceSearchStatus.idle);
    expect(search.state.results, isEmpty);
  });

  test('fails without hanging, and retries', () async {
    final FakePlannerRepository repository = FakePlannerRepository()
      ..searchAnswer = const PlannerFailure(PlannerFailureReason.offline);
    final PlaceSearchCubit search = cubit(repository)..changed('cali');
    await settle();

    expect(search.state.status, PlaceSearchStatus.failure);
    expect(search.state.offline, isTrue);

    repository.searchAnswer = <PlannerPlace>[medellin];
    search.retry();
    await settle();
    expect(search.state.status, PlaceSearchStatus.loaded);
    expect(search.state.results.single, medellin);
  });
}
