import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/location/presentation/cubit/vehicle_location_cubit.dart';
import 'package:roadway/src/features/weather/data/repository/roadway_api_weather_repository.dart';
import 'package:roadway/src/features/weather/domain/repository/weather_repository.dart';
import 'package:roadway/src/features/weather/presentation/cubit/weather_cubit.dart';

void initializeWeatherDependencies() {
  sl
    ..registerLazySingleton<WeatherRepository>(
      () => RoadwayApiWeatherRepository(
        baseUrl: Environment().roadwayApiUrl,
        token: sl<AuthRepository>().apiToken,
      ),
    )
    ..registerLazySingleton<WeatherCubit>(
      () => WeatherCubit(
        repository: sl<WeatherRepository>(),
        positions: devicePositions(sl<VehicleLocationCubit>()),
      ),
    );
}

/// Where the device is, as reported (before snapping to a road): the fix the
/// location cubit already has, then every new one.
Stream<GeoPoint> devicePositions(VehicleLocationCubit location) async* {
  if (location.state case VehicleLocated(:final spot)) yield spot.reported;
  await for (final VehicleLocationState state in location.stream) {
    if (state case VehicleLocated(:final spot)) yield spot.reported;
  }
}
