import 'package:appwrite/appwrite.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/features/auth/data/repository/appwrite_auth_repository.dart';
import 'package:roadway/src/features/auth/data/source/google_id_token_source.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/auth/domain/usecase/auth_usecase.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/vehicle/data/repository/roadway_api_catalog_repository.dart';
import 'package:roadway/src/features/vehicle/domain/repository/vehicle_catalog_repository.dart';

void initializeAuthDependencies() {
  sl
    ..registerLazySingleton<AuthRepository>(
      () => AppwriteAuthRepository(
        client: sl<Client>(),
        google: NativeGoogleSignIn(
          webClientId: Environment().googleWebClientId,
          iosClientId: Environment().googleIosClientId,
        ),
      ),
    )
    ..registerLazySingleton<AuthUsecase>(
      () => AuthUsecase(repository: sl<AuthRepository>()),
    )
    // Checks the stored session right away: the router waits on it.
    ..registerSingleton<SessionCubit>(
      SessionCubit(usecase: sl<AuthUsecase>())..check(),
    )
    ..registerLazySingleton<VehicleCatalogRepository>(
      () => RoadwayApiCatalogRepository(
        baseUrl: Environment().roadwayApiUrl,
        token: sl<AuthRepository>().apiToken,
      ),
    );
}
