import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/router/router.dart';
import 'package:roadway/src/features/app/presentation/cubit/app_cubit.dart';
import 'package:roadway/src/features/splash/presentation/widgets/launch_intro.dart';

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
      child: Builder(
        builder: (BuildContext context) {
          final AppState state = context.watch<AppCubit>().state;

          return MaterialApp.router(
            title: 'Roadway',
            theme: state.lightTheme,
            darkTheme: state.darkTheme,
            themeMode: state.themeMode,
            locale: state.locale,
            supportedLocales: AppState.supportedLocales,
            localizationsDelegates: GlobalMaterialLocalizations.delegates,
            routerConfig: _router,
            // Status bar icons follow the theme; screens over photos set
            // their own.
            builder: (BuildContext context, Widget? child) {
              final bool dark = Theme.of(context).brightness == Brightness.dark;
              return AnnotatedRegion<SystemUiOverlayStyle>(
                value:
                    (dark
                            ? SystemUiOverlayStyle.light
                            : SystemUiOverlayStyle.dark)
                        .copyWith(
                          statusBarColor: Colors.transparent,
                          systemNavigationBarColor: Colors.transparent,
                          systemNavigationBarContrastEnforced: false,
                        ),
                // The launch animation plays over the first screen.
                child: LaunchIntro(child: child!),
              );
            },
          );
        },
      ),
    );
  }
}
