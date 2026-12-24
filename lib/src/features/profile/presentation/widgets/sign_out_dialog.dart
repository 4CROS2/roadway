import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoDialogAction;
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';

/// Asks with the platform's own dialog before signing out, and signs out if
/// confirmed. The router then leaves the app for the login.
Future<void> confirmSignOut(BuildContext context) async {
  final bool apple = switch (Theme.of(context).platform) {
    TargetPlatform.iOS || TargetPlatform.macOS => true,
    _ => false,
  };
  final bool? confirmed = await showAdaptiveDialog<bool>(
    context: context,
    builder: (BuildContext context) {
      Widget action(String label, bool value, {bool destructive = false}) {
        void close() => Navigator.of(context).pop(value);
        if (apple) {
          return CupertinoDialogAction(
            isDestructiveAction: destructive,
            isDefaultAction: !destructive,
            onPressed: close,
            child: Text(label),
          );
        }
        return TextButton(
          onPressed: close,
          style: TextButton.styleFrom(
            foregroundColor: destructive
                ? Theme.of(context).colorScheme.error
                : context.palette.ink,
          ),
          child: Text(label),
        );
      }

      return AlertDialog.adaptive(
        title: const Text('¿Cerrar sesión?'),
        content: const Text(
          'Tus preferencias se quedan en este teléfono; tu vehículo, en tu '
          'cuenta.',
        ),
        actions: <Widget>[
          action('Cancelar', false),
          action('Cerrar sesión', true, destructive: true),
        ],
      );
    },
  );
  if (confirmed ?? false) await sl<SessionCubit>().signOut();
}
