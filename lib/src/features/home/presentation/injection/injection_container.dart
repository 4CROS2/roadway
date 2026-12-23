import 'package:roadway/injection_container.dart';
import 'package:roadway/src/features/home/data/repository/sample_home_repository.dart';
import 'package:roadway/src/features/home/domain/repository/home_repository.dart';
import 'package:roadway/src/features/home/domain/usecase/home_usecase.dart';
import 'package:roadway/src/features/home/presentation/cubit/home_cubit.dart';

void initializeHomeDependencies() {
  // Sample data until trips and vehicles come from the backend.
  // No trip in progress until trips are stored: home shows the car parked.
  sl.registerLazySingleton<HomeRepository>(
    () => const SampleHomeRepository(withActiveTrip: false),
  );
  sl.registerLazySingleton<HomeUsecase>(
    () => HomeUsecase(repository: sl<HomeRepository>()),
  );
  // One cubit for the app's lifetime: the home tab keeps its state across
  // tab switches.
  sl.registerLazySingleton<HomeCubit>(
    () => HomeCubit(usecase: sl<HomeUsecase>())..load(),
  );
}
