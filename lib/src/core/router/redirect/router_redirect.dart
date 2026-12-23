import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';

class RouterRedirect {
  static const String launch = '/launch';
  static const String login = '/login';
  static const String register = '/register';

  /// Keeps the app behind the login: while the stored session is checked the
  /// launch screen shows; signed out, only the login and registration are
  /// reachable; signed in, those screens send to home, except the
  /// registration's vehicle step, which runs signed in.
  static FutureOr<String?> call(BuildContext context, GoRouterState state) {
    final String path = state.matchedLocation;
    final bool onAuth = path == login || path.startsWith(register);
    return switch (sl<SessionCubit>().state) {
      SessionChecking() => path == launch ? null : launch,
      SignedOut() => onAuth ? null : login,
      SignedIn() => path == launch || path == login ? '/home' : null,
    };
  }
}
