import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/profile/presentation/widgets/theme_mode_picker.dart';
import 'package:roadway_icons/roadway_icons.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return BlocBuilder<SessionCubit, SessionState>(
      bloc: sl<SessionCubit>(),
      builder: (BuildContext context, SessionState state) {
        final SignedIn? signedIn = state is SignedIn ? state : null;
        return ColoredBox(
          color: palette.background,
          child: SafeArea(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 120),
              children: <Widget>[
                Text(
                  'Perfil',
                  style: text.headlineMedium!.copyWith(
                    color: palette.ink,
                    fontWeight: FontWeight.w600,
                    letterSpacing: -0.8,
                  ),
                ),
                if (signedIn != null) ...<Widget>[
                  const SizedBox(height: 24),
                  Row(
                    children: <Widget>[
                      DuotoneIcon(
                        RoadwayIcons.userCircle,
                        size: 52,
                        color: palette.ink,
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              signedIn.user.name,
                              style: text.titleMedium!.copyWith(
                                color: palette.ink,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            Text(
                              signedIn.user.email,
                              style: text.bodyMedium!.copyWith(
                                color: palette.inkMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 32),
                Text(
                  'Apariencia',
                  style: text.titleMedium!.copyWith(
                    color: palette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Automático sigue el modo de tu teléfono.',
                  style: text.bodyMedium!.copyWith(color: palette.inkMuted),
                ),
                const SizedBox(height: 14),
                const ThemeModePicker(),
                const SizedBox(height: 32),
                OutlinedActionButton(
                  label: 'Cerrar sesión',
                  icon: const DuotoneIcon(RoadwayIcons.signOut),
                  onPressed: sl<SessionCubit>().signOut,
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
