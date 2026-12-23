import 'package:appwrite/appwrite.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/appwrite/appwrite_init.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/environment/mapbox_init.dart';
import 'package:roadway/src/core/platform/haptics.dart';

void initEnvironmentContainer() {
  sl.registerLazySingleton<Client>(() => Client());
  sl.registerLazySingleton<Haptics>(() => const SystemHaptics());
  sl.registerSingleton<Appwrite>(Appwrite());
  initializeMapbox(Environment());
}
