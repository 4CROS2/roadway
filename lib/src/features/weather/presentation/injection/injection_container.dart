import 'dart:async';

import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/drive/presentation/cubit/drive_cubit.dart';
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
        positions: devicePositions(
          sl<VehicleLocationCubit>(),
          sl<DriveCubit>(),
        ),
      ),
    );
}

/// Where the device is, as reported (before snapping to a road): the fix the
/// location cubit already has, then every new one, from it or from the drive
/// that takes its place.
Stream<GeoPoint> devicePositions(
  VehicleLocationCubit location,
  DriveCubit drive,
) => Stream<GeoPoint>.multi((MultiStreamController<GeoPoint> controller) {
  void located(VehicleLocationState state) {
    if (state case VehicleLocated(:final spot)) controller.add(spot.reported);
  }

  located(location.state);
  final List<StreamSubscription<Object?>> sources =
      <StreamSubscription<Object?>>[
        location.stream.listen(located),
        drive.stream.map((DriveState state) => state.pose).distinct().listen((
          pose,
        ) {
          if (pose != null) controller.add(pose.position);
        }),
      ];
  controller.onCancel = () => Future.wait(<Future<void>>[
    for (final StreamSubscription<Object?> source in sources) source.cancel(),
  ]);
});
