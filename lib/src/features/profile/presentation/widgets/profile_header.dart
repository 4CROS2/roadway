import 'package:roadway/src/core/state/status.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/auth/presentation/widgets/auth_failure_note.dart';
import 'package:roadway/src/features/profile/domain/usecase/profile_usecase.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_name_cubit.dart';
import 'package:roadway/src/features/profile/presentation/widgets/profile_layout.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// The account's initials on a soft accent gradient; a person glyph when
/// there is no name.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name, this.size = 56});

  final String name;
  final double size;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final String initials = ProfileUsecase.initialsOf(name);
    return ExcludeSemantics(
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[
              palette.routes.withValues(alpha: 0.18),
              palette.lodging.withValues(alpha: 0.18),
            ],
          ),
          border: Border.all(
            color: palette.routes.withValues(alpha: 0.35),
            width: 1.5,
          ),
        ),
        child: initials.isEmpty
            ? DuotoneIcon(
                RoadwayIcons.user,
                size: size * 0.48,
                color: palette.routes,
                secondaryColor: palette.routes.withValues(alpha: 0.35),
              )
            : Text(
                initials,
                style: context.textTheme.titleLarge!.copyWith(
                  color: palette.routes,
                  fontWeight: FontWeight.w700,
                  fontSize: size * 0.36,
                  letterSpacing: 0.5,
                ),
              ),
      ),
    );
  }
}

/// The menu's header: who is signed in. Tapping it opens the account.
class ProfileHeader extends StatelessWidget {
  const ProfileHeader({super.key, required this.user, required this.onPressed});

  final AuthUser user;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final String name = user.name.trim().isEmpty ? 'Viajero' : user.name;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.98,
      semanticLabel: 'Cuenta, $name, ${user.email}',
      child: ProfileCard(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: <Widget>[
            ProfileAvatar(name: user.name),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleMedium!.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    user.email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyMedium!.copyWith(color: palette.inkMuted),
                  ),
                ],
              ),
            ),
            DuotoneIcon(
              RoadwayIcons.caretRight,
              size: 18,
              color: palette.inkMuted,
            ),
          ],
        ),
      ),
    );
  }
}

/// Opens a sheet to change the account's name.
Future<void> showNameEditor(BuildContext context, String name) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (_) => BlocProvider<ProfileNameCubit>(
      create: (_) => ProfileNameCubit(
        usecase: sl<ProfileUsecase>(),
        session: sl<SessionCubit>(),
        initialName: name,
      ),
      child: _NameSheet(initialName: name),
    ),
  );
}

class _NameSheet extends StatefulWidget {
  const _NameSheet({required this.initialName});

  final String initialName;

  @override
  State<_NameSheet> createState() => _NameSheetState();
}

class _NameSheetState extends State<_NameSheet> {
  late final TextEditingController _controller = TextEditingController(
    text: widget.initialName,
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final ProfileNameCubit cubit = context.read<ProfileNameCubit>();
    await cubit.save();
    if (cubit.state.status == Status.ready && mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final ProfileNameState state = context.watch<ProfileNameCubit>().state;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        0,
        24,
        24 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Tu nombre',
            style: text.titleLarge!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Así te saludamos en la app.',
            style: text.bodyMedium!.copyWith(color: palette.inkMuted),
          ),
          const SizedBox(height: 18),
          RoadwayTextField(
            label: 'Nombre',
            controller: _controller,
            autofocus: true,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            autofillHints: const <String>[AutofillHints.name],
            errorText: state.nameError,
            onChanged: context.read<ProfileNameCubit>().nameChanged,
            onSubmitted: (_) => _save(),
          ),
          if (state.failure != null) ...<Widget>[
            const SizedBox(height: 14),
            AuthFailureNote(state.failure!),
          ],
          const SizedBox(height: 20),
          PrimaryButton(
            label: 'Guardar',
            busy: state.status == Status.loading,
            onPressed: _save,
          ),
        ],
      ),
    );
  }
}
