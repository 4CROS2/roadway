import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/router/router.dart';
import 'package:roadway/src/core/theme/theme.dart';
import 'package:roadway/src/features/app/presentation/cubit/app_cubit.dart';

class AppPage extends StatefulWidget {
  const AppPage({super.key});

  @override
  State<AppPage> createState() => _AppPageState();
}

class _AppPageState extends State<AppPage> {
  late final GoRouter _router;

  @override
  void initState() {
    super.initState();
    _router = AppRouter.router;
  }

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AppCubit>(
      create: (context) => sl<AppCubit>(),
      child: BlocBuilder<AppCubit, AppState>(
        builder: (BuildContext context, AppState state) {
          return MaterialApp.router(
            title: 'Roadway',
            theme: LightTheme.fromRemoteColors(
              state.appConfiguration.lightRemoteColors,
            ),
            darkTheme: DarkTheme.fromRemoteColors(
              state.appConfiguration.darkRemoteColors,
            ),
            themeMode: .dark,//state.appConfiguration.userPreference.themeMode,
            routerConfig: _router,
          );
        },
      ),
    );
  }
}
