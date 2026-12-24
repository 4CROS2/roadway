import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';

/// Changes to the signed-in account. Failures are thrown as [AuthException].
abstract interface class AccountRepository {
  /// Renames the account and returns it as it is now.
  Future<AuthUser> rename(String name);
}

/// Facts about the installed app.
abstract interface class AppInfoRepository {
  /// "1.0.0 (1)".
  Future<String> version();
}
