import 'package:appwrite/appwrite.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/features/app/data/datasource/preference_store.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/profile/data/repository/appwrite_account_repository.dart';
import 'package:roadway/src/features/profile/data/repository/local_travel_preferences_repository.dart';
import 'package:roadway/src/features/profile/domain/repository/account_repository.dart';
import 'package:roadway/src/features/profile/domain/repository/travel_preferences_repository.dart';
import 'package:roadway/src/features/profile/domain/usecase/profile_usecase.dart';
import 'package:roadway/src/features/profile/domain/usecase/travel_preferences_usecase.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:roadway/src/features/profile/presentation/cubit/travel_preferences_cubit.dart';

/// Needs the app's [PreferenceStore] and the auth dependencies registered
/// first.
void initializeProfileDependencies() {
  sl
    ..registerLazySingleton<TravelPreferencesRepository>(
      () => LocalTravelPreferencesRepository(store: sl<PreferenceStore>()),
    )
    ..registerLazySingleton<TravelPreferencesUsecase>(
      () => TravelPreferencesUsecase(
        repository: sl<TravelPreferencesRepository>(),
      ),
    )
    // One for the app's lifetime: the planner reads the same preferences
    // the profile edits.
    ..registerLazySingleton<TravelPreferencesCubit>(
      () => TravelPreferencesCubit(usecase: sl<TravelPreferencesUsecase>()),
    )
    ..registerLazySingleton<AccountRepository>(
      () => AppwriteAccountRepository(client: sl<Client>()),
    )
    ..registerLazySingleton<AppInfoRepository>(
      () => const PackageAppInfoRepository(),
    )
    ..registerLazySingleton<ProfileUsecase>(
      () => ProfileUsecase(
        auth: sl<AuthRepository>(),
        account: sl<AccountRepository>(),
        appInfo: sl<AppInfoRepository>(),
      ),
    )
    ..registerLazySingleton<ProfileCubit>(
      () => ProfileCubit(
        usecase: sl<ProfileUsecase>(),
        session: sl<SessionCubit>(),
      ),
    );
}
