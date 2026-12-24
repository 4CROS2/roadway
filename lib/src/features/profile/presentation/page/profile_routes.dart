import 'package:go_router/go_router.dart';
import 'package:roadway/src/features/profile/presentation/page/about_page.dart';
import 'package:roadway/src/features/profile/presentation/page/account_page.dart';
import 'package:roadway/src/features/profile/presentation/page/appearance_page.dart';
import 'package:roadway/src/features/profile/presentation/page/language_page.dart';
import 'package:roadway/src/features/profile/presentation/page/travel_preferences_page.dart';
import 'package:roadway/src/features/profile/presentation/page/vehicle_editor_page.dart';
import 'package:roadway/src/features/profile/presentation/page/vehicle_page.dart';

/// The pages the profile menu opens, under `/profile`.
abstract final class ProfileRoutes {
  static const String account = '/profile/account';
  static const String vehicle = '/profile/vehicle';
  static const String vehicleEditor = '/profile/vehicle/edit';
  static const String travel = '/profile/travel';
  static const String appearance = '/profile/appearance';
  static const String language = '/profile/language';
  static const String about = '/profile/about';

  /// Sub-routes of the profile branch.
  static List<RouteBase> get routes => <RouteBase>[
    GoRoute(path: 'account', builder: (_, _) => const AccountPage()),
    GoRoute(
      path: 'vehicle',
      builder: (_, _) => const VehiclePage(),
      routes: <RouteBase>[
        GoRoute(path: 'edit', builder: (_, _) => const VehicleEditorPage()),
      ],
    ),
    GoRoute(path: 'travel', builder: (_, _) => const TravelPreferencesPage()),
    GoRoute(path: 'appearance', builder: (_, _) => const AppearancePage()),
    GoRoute(path: 'language', builder: (_, _) => const LanguagePage()),
    GoRoute(path: 'about', builder: (_, _) => const AboutPage()),
  ];
}
