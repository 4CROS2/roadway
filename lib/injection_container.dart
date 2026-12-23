import 'package:get_it/get_it.dart';
import 'package:roadway/src/features/app/injection_container.dart';
import 'package:roadway/src/features/auth/presentation/injection/injection_container.dart';
import 'package:roadway/src/features/home/presentation/injection/injection_container.dart';
import 'package:roadway/src/features/location/presentation/injection/injection_container.dart';
import 'package:roadway/src/features/shell/presentation/injection/injection_container.dart';
import 'package:roadway/src/features/weather/presentation/injection/injection_container.dart';
import 'package:roadway/src/core/environment/injection_container.dart';

final sl = GetIt.instance;

Future<void> injectionContainer() async {
  initEnvironmentContainer();
  await initAppContainer();
  initializeAuthDependencies();
  initializeHomeDependencies();
  initializeLocationDependencies();
  initializeWeatherDependencies();
  initializeShellDependencies();
}
