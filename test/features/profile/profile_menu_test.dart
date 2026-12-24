import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/platform/haptics.dart';
import 'package:roadway/src/features/app/domain/entity/app_configuration.dart';
import 'package:roadway/src/features/app/domain/repository/app_repository.dart';
import 'package:roadway/src/features/app/domain/usecase/app_usecase.dart';
import 'package:roadway/src/features/app/presentation/cubit/app_cubit.dart';
import 'package:roadway/src/features/auth/domain/usecase/auth_usecase.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/profile/domain/usecase/profile_usecase.dart';
import 'package:roadway/src/features/profile/domain/usecase/travel_preferences_usecase.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:roadway/src/features/profile/presentation/cubit/travel_preferences_cubit.dart';
import 'package:roadway/src/features/profile/presentation/page/profile_page.dart';

import 'profile_fakes.dart';

final class _NoHaptics implements Haptics {
  @override
  void impact() {}
  @override
  void selection() {}
}

final class _AppRepository implements AppRepository {
  @override
  Stream<AppConfiguration> watchAppConfiguration() => const Stream.empty();
  @override
  ThemeMode? storedThemeMode() => ThemeMode.dark;
  @override
  Future<void> saveThemeMode(ThemeMode mode) async {}
}

void main() {
  late SessionCubit session;
  late ProfileCubit profile;
  late TravelPreferencesCubit travel;
  late AppCubit app;

  setUp(() async {
    sl.registerSingleton<Haptics>(_NoHaptics());
    final FakeAuthRepository auth = FakeAuthRepository(saved: qashqai);
    session = SessionCubit(usecase: AuthUsecase(repository: auth))
      ..signedIn(ana);
    profile = ProfileCubit(
      usecase: ProfileUsecase(
        auth: auth,
        account: FakeAccountRepository(),
        appInfo: FakeAppInfo(),
      ),
      session: session,
    );
    travel = TravelPreferencesCubit(
      usecase: TravelPreferencesUsecase(
        repository: FakeTravelPreferencesRepository(),
      ),
    );
    app = AppCubit(usecase: AppUsecase(repository: _AppRepository()));
  });

  tearDown(() async {
    await sl.reset();
    await Future.wait(<Future<void>>[
      session.close(),
      profile.close(),
      travel.close(),
      app.close(),
    ]);
  });

  Future<void> pumpMenu(WidgetTester tester) async {
    const List<String> pages = <String>[
      'account',
      'vehicle',
      'travel',
      'appearance',
      'language',
      'about',
    ];
    final GoRouter router = GoRouter(
      initialLocation: '/profile',
      routes: <RouteBase>[
        GoRoute(
          path: '/profile',
          builder: (_, _) => MultiBlocProvider(
            providers: <BlocProvider<dynamic>>[
              BlocProvider<SessionCubit>.value(value: session),
              BlocProvider<ProfileCubit>.value(value: profile),
              BlocProvider<TravelPreferencesCubit>.value(value: travel),
            ],
            child: const ProfileMenuView(),
          ),
          routes: <RouteBase>[
            for (final String page in pages)
              GoRoute(
                path: page,
                builder: (_, _) => Scaffold(body: Text('page:$page')),
              ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      BlocProvider<AppCubit>.value(
        value: app,
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('shows each entry with its current value', (
    WidgetTester tester,
  ) async {
    await pumpMenu(tester);

    expect(find.text('Ana Ruiz'), findsOneWidget);
    expect(find.text('Nissan Qashqai 2022'), findsOneWidget);
    expect(find.text(r'Gasolina · $4.230/L · Categoría I'), findsOneWidget);
    expect(find.text('Oscuro'), findsOneWidget);
    expect(find.text('Español'), findsOneWidget);
    expect(find.text('Versión 1.0.0 (1)'), findsOneWidget);
  });

  for (final (String entry, String page) in <(String, String)>[
    ('Ana Ruiz', 'account'),
    ('Mi vehículo', 'vehicle'),
    ('Preferencias de viaje', 'travel'),
    ('Apariencia', 'appearance'),
    ('Idioma', 'language'),
    ('Acerca de', 'about'),
  ]) {
    testWidgets('"$entry" opens its page', (WidgetTester tester) async {
      await pumpMenu(tester);

      await tester.scrollUntilVisible(
        find.text(entry),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(find.text(entry));
      await tester.pumpAndSettle();

      expect(find.text('page:$page'), findsOneWidget);
    });
  }

  testWidgets('asks before signing out', (WidgetTester tester) async {
    await pumpMenu(tester);

    await tester.scrollUntilVisible(
      find.text('Cerrar sesión'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Cerrar sesión'));
    await tester.pumpAndSettle();

    expect(find.text('¿Cerrar sesión?'), findsOneWidget);

    await tester.tap(find.text('Cancelar'));
    await tester.pumpAndSettle();

    expect(session.state, isA<SignedIn>());
  });
}
