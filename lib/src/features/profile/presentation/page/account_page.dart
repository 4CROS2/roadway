import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_header.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway/src/features/profile/presentation/widgets/sign_out_dialog.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// The account: name (editable), email and signing out.
class AccountPage extends StatelessWidget {
  const AccountPage({super.key});

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Color error = Theme.of(context).colorScheme.error;
    return BlocProvider<SessionCubit>.value(
      value: sl<SessionCubit>(),
      child: Builder(
        builder: (BuildContext context) {
          final SessionState session = context.watch<SessionCubit>().state;

          if (session is! SignedIn) {
            return const ProfileSubpage(title: 'Cuenta', children: <Widget>[]);
          }
          final String name = session.user.name;
          return ProfileSubpage(
            title: 'Cuenta',
            children: <Widget>[
              const SizedBox(height: 16),
              Center(child: ProfileAvatar(name: name, size: 88)),
              const SizedBox(height: 12),
              Text(
                name.trim().isEmpty ? 'Viajero' : name,
                textAlign: TextAlign.center,
                style: text.titleLarge!.copyWith(
                  color: palette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
              ProfileMenuGroup(
                rows: <Widget>[
                  ProfileRow(
                    icon: RoadwayIcons.user,
                    tone: palette.routes,
                    title: 'Nombre',
                    detail: name.trim().isEmpty ? 'Sin nombre' : name,
                    onPressed: () => showNameEditor(context, name),
                  ),
                  ProfileRow(
                    icon: RoadwayIcons.envelope,
                    tone: palette.lodging,
                    title: 'Correo',
                    detail: session.user.email,
                  ),
                ],
              ),
              ProfileMenuGroup(
                rows: <Widget>[
                  ProfileRow(
                    icon: RoadwayIcons.signOut,
                    tone: error,
                    titleColor: error,
                    title: 'Cerrar sesión',
                    showChevron: false,
                    onPressed: () => confirmSignOut(context),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}
