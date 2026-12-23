import 'package:roadway/injection_container.dart';
import 'package:roadway/src/features/app/data/datasource/app_datasource.dart';
import 'package:roadway/src/features/app/data/datasource/preference_store.dart';
import 'package:roadway/src/features/app/data/repository/app_repository_impl.dart';
import 'package:roadway/src/features/app/domain/repository/app_repository.dart';
import 'package:roadway/src/features/app/domain/usecase/app_usecase.dart';
import 'package:roadway/src/features/app/presentation/cubit/app_cubit.dart';

Future<void> initAppContainer() async {
  sl.registerLazySingleton<AppDatasource>(() => AppDatasourceImpl());

  // Opened before the first frame so the saved theme applies from the start.
  PreferenceStore preferences;
  try {
    preferences = SharedPreferenceStore(
      preferences: await SharedPreferenceStore.open(),
    );
  } on Exception {
    // Storage unavailable: the app still opens, with the default theme.
    preferences = MemoryPreferenceStore();
  }
  sl.registerSingleton<PreferenceStore>(preferences);

  sl.registerLazySingleton<AppRepository>(
    () => AppRepositoryImpl(
      datasource: sl<AppDatasource>(),
      preferences: sl<PreferenceStore>(),
    ),
  );

  sl.registerLazySingleton<AppUsecase>(
    () => AppUsecase(repository: sl<AppRepository>()),
  );

  sl.registerLazySingleton<AppCubit>(() => AppCubit(usecase: sl<AppUsecase>()));
}
