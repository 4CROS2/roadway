import 'dart:async';
import 'dart:io';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/models.dart' as models;
import 'package:package_info_plus/package_info_plus.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/profile/domain/repository/account_repository.dart';

/// The Appwrite account of the current session.
final class AppwriteAccountRepository implements AccountRepository {
  AppwriteAccountRepository({required Client client})
    : _account = Account(client);

  final Account _account;

  @override
  Future<AuthUser> rename(String name) async {
    try {
      final models.User user = await _account.updateName(name: name);
      return AuthUser(
        id: user.$id,
        name: user.name,
        email: user.email,
        hasVehicle: user.prefs.data['vehicle'] is Map,
      );
    } on AppwriteException catch (error) {
      throw AuthException(
        error.code == null ? AuthFailure.network : AuthFailure.unknown,
        error.message,
      );
    } on SocketException {
      throw const AuthException(AuthFailure.network);
    } on TimeoutException {
      throw const AuthException(AuthFailure.network);
    }
  }
}

/// The version from the platform's package metadata.
final class PackageAppInfoRepository implements AppInfoRepository {
  const PackageAppInfoRepository();

  @override
  Future<String> version() async {
    final PackageInfo info = await PackageInfo.fromPlatform();
    return info.buildNumber.isEmpty
        ? info.version
        : '${info.version} (${info.buildNumber})';
  }
}
