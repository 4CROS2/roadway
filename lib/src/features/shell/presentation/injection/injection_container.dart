import 'package:roadway/injection_container.dart';
import 'package:roadway/src/features/shell/presentation/cubit/tab_history_cubit.dart';

void initializeShellDependencies() {
  sl.registerLazySingleton<TabHistoryCubit>(TabHistoryCubit.new);
}
