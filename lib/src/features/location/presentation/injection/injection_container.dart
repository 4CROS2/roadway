import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/features/location/data/repository/geolocator_location_repository.dart';
import 'package:roadway/src/features/location/data/repository/mapbox_features_repository.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';
import 'package:roadway/src/features/location/domain/usecase/vehicle_location_usecase.dart';
import 'package:roadway/src/features/location/presentation/cubit/vehicle_location_cubit.dart';

void initializeLocationDependencies() {
  sl
    ..registerLazySingleton<LocationRepository>(
      () => const GeolocatorLocationRepository(),
    )
    ..registerLazySingleton<MapFeaturesRepository>(
      () => MapboxFeaturesRepository(
        accessToken: Environment().mapboxAccessToken,
      ),
    )
    ..registerLazySingleton<VehicleLocationUsecase>(
      () => VehicleLocationUsecase(
        location: sl<LocationRepository>(),
        features: sl<MapFeaturesRepository>(),
      ),
    )
    ..registerLazySingleton<VehicleLocationCubit>(
      () => VehicleLocationCubit(usecase: sl<VehicleLocationUsecase>()),
    );
}
