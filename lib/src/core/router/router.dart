import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';
import 'package:roadway/src/core/router/branch/branches.dart';
import 'package:roadway/src/core/router/branch/shell_branches.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/router/redirect/router_redirect.dart';
import 'package:roadway/src/core/router/redirect/session_listenable.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/shell/presentation/page/shell.dart';

class AppRouter {
  const AppRouter._();

  static final GlobalKey<NavigatorState> navigatorKey =
      GlobalKey<NavigatorState>();
  static final GlobalKey<StatefulNavigationShellState> shellNavigatorKey =
      GlobalKey<StatefulNavigationShellState>();

  static GoRouter get router => _router;

  static final GoRouter _router = GoRouter(
    initialLocation: RouterRedirect.launch,
    // Re-checks the redirect when the session changes.
    refreshListenable: CubitListenable(sl<SessionCubit>()),
    navigatorKey: navigatorKey,
    debugLogDiagnostics: true,
    redirect: RouterRedirect.call,
    routes: [
      StatefulShellRoute.indexedStack(
        key: shellNavigatorKey,
        parentNavigatorKey: navigatorKey,
        builder: (_, GoRouterState state, navigationShell) => Shell(
          // Detail screens pushed inside a tab cover the tab bar.
          showBar: state.uri.pathSegments.length <= 1,
          child: navigationShell,
        ),
        branches: ShellBranches.routes,
      ),
      ...Branches.routes,
    ],
  );
}
