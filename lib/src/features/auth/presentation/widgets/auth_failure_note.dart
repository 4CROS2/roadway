import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/presentation/widgets/auth_failure_text.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// An authentication failure explained in place, announced to screen
/// readers.
class AuthFailureNote extends StatelessWidget {
  const AuthFailureNote(this.failure, {super.key});

  final AuthFailure failure;

  @override
  Widget build(BuildContext context) {
    final Color error = Theme.of(context).colorScheme.error;
    return Semantics(
      liveRegion: true,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: error.withValues(alpha: 0.08),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            DuotoneIcon(RoadwayIcons.warningCircle, size: 20, color: error),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                failure.message,
                style: context.textTheme.bodyMedium!.copyWith(
                  color: context.palette.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
