import 'package:go_router/go_router.dart';
import 'package:roadway/src/core/router/branch/branch.dart';
import 'package:roadway/src/features/destination/presentation/page/destination_page.dart';
import 'package:roadway/src/features/home/presentation/page/home_page.dart';
import 'package:roadway/src/features/places/presentation/page/places_routes.dart';
import 'package:roadway/src/features/profile/presentation/page/profile_page.dart';
import 'package:roadway/src/features/profile/presentation/page/profile_routes.dart';
import 'package:roadway/src/features/search/presentation/page/search_page.dart';
import 'package:roadway/src/features/trips/presentation/page/trips_page.dart';

class ShellBranches {
  static final List<Branch> _all = <Branch>[
    .register(
      path: '/home',
      builder: (_, _) => const HomePage(),
      routes: <RouteBase>[
        GoRoute(
          path: 'destination/:id',
          builder: (_, GoRouterState state) =>
              DestinationPage(id: state.pathParameters['id']!),
        ),
        // /home/lodging, /home/fuel, /home/charging (?lat=&lon=&name=).
        ...PlacesRoutes.routes,
      ],
    ),
    .register(path: '/search', builder: (_, _) => const SearchPage()),
    .register(path: '/trips', builder: (_, _) => const TripsPage()),
    .register(
      path: '/profile',
      builder: (_, _) => const ProfilePage(),
      routes: ProfileRoutes.routes,
    ),
  ];

  static List<StatefulShellBranch> get routes =>
      _all.map((branch) => branch.toStatefulShellBranch()).toList();
}
