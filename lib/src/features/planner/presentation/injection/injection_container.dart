import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/home/presentation/cubit/home_cubit.dart';
import 'package:roadway/src/features/planner/data/repository/roadway_api_planner_repository.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';
import 'package:roadway/src/features/planner/presentation/cubit/planner_cubit.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

void initializePlannerDependencies() {
  sl
    ..registerLazySingleton<PlannerRepository>(
      () => RoadwayApiPlannerRepository(
        baseUrl: Environment().roadwayApiUrl,
        token: sl<AuthRepository>().apiToken,
      ),
    )
    // A singleton, like the other tabs' cubits: the plan survives switching
    // tabs.
    ..registerLazySingleton<PlannerCubit>(
      () => PlannerCubit(
        repository: sl<PlannerRepository>(),
        vehicle: _travellerVehicle,
      ),
    );
}

/// The traveller's saved vehicle; without one, the home screen's.
Future<Vehicle?> _travellerVehicle() async {
  Vehicle? vehicle;
  try {
    vehicle = await sl<AuthRepository>().vehicle();
  } on Exception {
    vehicle = null;
  }
  if (vehicle != null) return vehicle;
  return switch (sl<HomeCubit>().state) {
    HomeLoaded(:final snapshot) => snapshot.vehicle,
    _ => null,
  };
}
