import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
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
      () => WeatherCubit(repository: sl<WeatherRepository>()),
    );
}
