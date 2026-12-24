import 'package:roadway/src/core/state/status.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/features/app/presentation/cubit/app_cubit.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/profile/domain/entity/travel_preferences.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:roadway/src/features/profile/presentation/cubit/travel_preferences_cubit.dart';
import 'package:roadway/src/features/profile/presentation/page/profile_routes.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_header.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway/src/features/profile/presentation/widgets/sign_out_dialog.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// The profile tab: a menu. Each entry shows its current value and opens
/// its own page.
class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiBlocProvider(
      providers: <BlocProvider<dynamic>>[
        BlocProvider<SessionCubit>.value(value: sl<SessionCubit>()),
        BlocProvider<ProfileCubit>.value(value: sl<ProfileCubit>()),
        BlocProvider<TravelPreferencesCubit>.value(
          value: sl<TravelPreferencesCubit>(),
        ),
      ],
      child: const ProfileMenuView(),
    );
  }
}

/// The menu itself, reading the session, profile, travel preferences and
/// app cubits from the context.
class ProfileMenuView extends StatelessWidget {
  const ProfileMenuView({super.key});

  static String themeLabel(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Automático',
    ThemeMode.light => 'Claro',
    ThemeMode.dark => 'Oscuro',
  };

  static String languageLabel(String code) =>
      code == 'en' ? 'English' : 'Español';

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final SessionState session = context.watch<SessionCubit>().state;
    final ProfileState profile = context.watch<ProfileCubit>().state;
    final TravelPreferences travel = context
        .watch<TravelPreferencesCubit>()
        .state
        .preferences;
    final ({ThemeMode theme, String language}) app = context
        .select<AppCubit, ({ThemeMode theme, String language})>(
          (AppCubit cubit) => (
            theme: cubit.state.themeMode,
            language: cubit.state.locale.languageCode,
          ),
        );
    final Vehicle? vehicle = profile.vehicle;
    final EnergySource energy = vehicle?.energy ?? EnergySource.gasoline;

    return ColoredBox(
      color: palette.background,
      child: SafeArea(
        bottom: false,
        child: ListView(
          padding: EdgeInsets.fromLTRB(
            24,
            24,
            24,
            MediaQuery.paddingOf(context).bottom + 16,
          ),
          children: <Widget>[
            Semantics(
              header: true,
              child: Text(
                'Perfil',
                style: text.headlineMedium!.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w600,
                  letterSpacing: -0.8,
                ),
              ),
            ),
            if (session is SignedIn) ...<Widget>[
              const SizedBox(height: 20),
              ProfileHeader(
                user: session.user,
                onPressed: () => context.push(ProfileRoutes.account),
              ),
            ],
            ProfileMenuGroup(
              title: 'Tu viaje',
              rows: <Widget>[
                ProfileRow(
                  icon: RoadwayIcons.car,
                  tone: palette.routes,
                  title: 'Mi vehículo',
                  detail: switch (profile.status) {
                    _ when vehicle != null => '${vehicle.name} ${vehicle.year}',
                    Status.initial || Status.loading => 'Cargando…',
                    Status.failure => 'No pudimos cargarlo',
                    Status.ready => 'Añade tu vehículo',
                  },
                  onPressed: () => context.push(ProfileRoutes.vehicle),
                ),
                ProfileRow(
                  icon: RoadwayIcons.gasPump,
                  tone: palette.fuel,
                  title: 'Preferencias de viaje',
                  detail:
                      '${energy.label} · '
                      '${Formatters.money(travel.priceFor(energy))}'
                      '/${energy.capacityUnit} · '
                      'Categoría ${travel.tollCategory.code}',
                  onPressed: () => context.push(ProfileRoutes.travel),
                ),
              ],
            ),
            ProfileMenuGroup(
              title: 'App',
              rows: <Widget>[
                ProfileRow(
                  icon: RoadwayIcons.circleHalf,
                  tone: palette.lodging,
                  title: 'Apariencia',
                  detail: themeLabel(app.theme),
                  onPressed: () => context.push(ProfileRoutes.appearance),
                ),
                ProfileRow(
                  icon: RoadwayIcons.compass,
                  tone: palette.charging,
                  title: 'Idioma',
                  detail: languageLabel(app.language),
                  onPressed: () => context.push(ProfileRoutes.language),
                ),
                ProfileRow(
                  icon: RoadwayIcons.info,
                  tone: palette.places,
                  title: 'Acerca de',
                  detail: profile.version == null
                      ? 'Versión y créditos'
                      : 'Versión ${profile.version}',
                  onPressed: () => context.push(ProfileRoutes.about),
                ),
              ],
            ),
            ProfileMenuGroup(
              rows: <Widget>[
                ProfileRow(
                  icon: RoadwayIcons.signOut,
                  tone: Theme.of(context).colorScheme.error,
                  titleColor: Theme.of(context).colorScheme.error,
                  title: 'Cerrar sesión',
                  showChevron: false,
                  onPressed: () => confirmSignOut(context),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
