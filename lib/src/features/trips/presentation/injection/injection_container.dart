import 'package:roadway/src/core/state/status.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/planner/presentation/cubit/planner_cubit.dart';
import 'package:roadway/src/features/trips/data/repository/roadway_api_trips_repository.dart';
import 'package:roadway/src/features/trips/domain/repository/trips_repository.dart';
import 'package:roadway/src/features/trips/presentation/cubit/trips_cubit.dart';

void initializeTripsDependencies() {
  sl
    ..registerLazySingleton<TripsRepository>(
      () => RoadwayApiTripsRepository(
        baseUrl: Environment().roadwayApiUrl,
        token: sl<AuthRepository>().apiToken,
      ),
    )
    ..registerLazySingleton<TripsCubit>(
      () => TripsCubit(
        repository: sl<TripsRepository>(),
        // A trip saved in the planner shows up here without a manual refresh.
        saved: sl<PlannerCubit>().stream
            .map((PlannerState state) => state.saveStatus)
            .distinct()
            .where((Status status) => status == Status.ready),
      ),
    );
}
