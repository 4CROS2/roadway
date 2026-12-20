import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/home/data/repository/sample_home_repository.dart';
import 'package:roadway/src/features/home/domain/entity/home_snapshot.dart';
import 'package:roadway/src/features/home/domain/repository/home_repository.dart';
import 'package:roadway/src/features/home/domain/usecase/home_usecase.dart';
import 'package:roadway/src/features/home/presentation/cubit/home_cubit.dart';

final class _FailingRepository implements HomeRepository {
  @override
  Future<HomeSnapshot> load() async => throw Exception('offline');
}

HomeCubit cubit(HomeRepository repository) =>
    HomeCubit(usecase: HomeUsecase(repository: repository));

void main() {
  test('loads the snapshot with the active trip progress', () async {
    final HomeCubit home = cubit(const SampleHomeRepository());
    addTearDown(home.close);

    await home.load();

    final HomeLoaded state = home.state as HomeLoaded;
    expect(state.progress, isNotNull);
    expect(state.progress!.trip, state.snapshot.activeTrip);
    expect(state.introPlayed, isFalse);
  });

  test('has no progress while planning', () async {
    final HomeCubit home = cubit(
      const SampleHomeRepository(withActiveTrip: false),
    );
    addTearDown(home.close);

    await home.load();

    expect((home.state as HomeLoaded).progress, isNull);
  });

  test('emits a failure when the snapshot cannot load', () async {
    final HomeCubit home = cubit(_FailingRepository());
    addTearDown(home.close);

    await home.load();

    expect(home.state, isA<HomeFailure>());
  });

  test('remembers that the intro played', () async {
    final HomeCubit home = cubit(const SampleHomeRepository());
    addTearDown(home.close);
    await home.load();

    home.markIntroPlayed();

    expect((home.state as HomeLoaded).introPlayed, isTrue);
  });
}
