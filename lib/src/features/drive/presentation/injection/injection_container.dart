import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/drive/data/repository/roadway_api_drive_repository.dart';
import 'package:roadway/src/features/drive/data/source/geolocator_drive_location_source.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_location_source.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_repository.dart';
import 'package:roadway/src/features/drive/domain/usecase/drive_usecase.dart';
import 'package:roadway/src/features/drive/presentation/cubit/drive_cubit.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';
import 'package:roadway/src/features/location/presentation/cubit/vehicle_location_cubit.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';

void initializeDriveDependencies() {
  sl
    ..registerLazySingleton<DriveRepository>(
      () => RoadwayApiDriveRepository(
        baseUrl: Environment().roadwayApiUrl,
        token: sl<AuthRepository>().apiToken,
      ),
    )
    ..registerLazySingleton<DriveLocationSource>(
      () => GeolocatorDriveLocationSource(
        hold: sl<VehicleLocationCubit>().pause,
        release: sl<VehicleLocationCubit>().resume,
      ),
    )
    ..registerLazySingleton<DriveUsecase>(
      () => DriveUsecase(
        repository: sl<DriveRepository>(),
        location: sl<LocationRepository>(),
        source: sl<DriveLocationSource>(),
        planner: sl<PlannerRepository>(),
      ),
    )
    // Shared: the planner prepares the trip the drive page shows.
    ..registerLazySingleton<DriveCubit>(
      () => DriveCubit(usecase: sl<DriveUsecase>()),
    );
}
