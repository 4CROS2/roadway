import 'package:go_router/go_router.dart';
import 'package:roadway/src/core/router/branch/branch.dart';
import 'package:roadway/src/features/auth/presentation/page/launch_page.dart';
import 'package:roadway/src/features/drive/presentation/page/drive_page.dart';
import 'package:roadway/src/features/login/presentation/page/login_page.dart';
import 'package:roadway/src/features/register/presentation/page/register_page.dart';

class Branches {
  static final List<Branch> _all = <Branch>[
    .register(path: '/launch', builder: (_, _) => const LaunchPage()),
    .register(path: '/login', builder: (_, _) => const LoginPage()),
    .register(path: '/register', builder: (_, _) => const RegisterPage()),
    // Over the tabs: the drive takes the whole screen.
    .register(path: '/drive', builder: (_, _) => const DrivePage()),
  ];

  static List<GoRoute> get routes =>
      _all.map((Branch branch) => branch.toGoRoute()).toList(growable: false);
}
