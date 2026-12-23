import 'dart:async';
import 'dart:io';

import 'package:appwrite/appwrite.dart';
import 'package:appwrite/enums.dart' as enums;
import 'package:appwrite/models.dart' as models;
import 'package:flutter/services.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/auth/data/source/google_id_token_source.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// Accounts and sessions on Appwrite. The vehicle is kept in the account's
/// preferences until the backend stores vehicles of its own.
final class AppwriteAuthRepository implements AuthRepository {
  AppwriteAuthRepository({required Client client, required this._google})
    : _account = Account(client);

  final Account _account;
  final GoogleIdTokenSource _google;

  static const String _vehicleKey = 'vehicle';

  @override
  Future<AuthUser?> currentUser() async {
    try {
      return _user(await _account.get());
    } on AppwriteException catch (error) {
      if (error.code == 401) return null;
      throw _failure(error);
    } on SocketException {
      throw const AuthException(AuthFailure.network);
    }
  }

  @override
  Future<AuthUser> signInWithPassword({
    required String email,
    required String password,
  }) => _guard(() async {
    await _closeStaleSession();
    await _account.createEmailPasswordSession(email: email, password: password);
    return _user(await _account.get());
  });

  @override
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
  }) => _guard(() async {
    await _closeStaleSession();
    await _account.create(
      userId: ID.unique(),
      email: email,
      password: password,
      name: name,
    );
    await _account.createEmailPasswordSession(email: email, password: password);
    return _user(await _account.get());
  });

  @override
  Future<EmailCodeChallenge> sendEmailCode(String email) => _guard(() async {
    final models.Token token = await _account.createEmailToken(
      userId: ID.unique(),
      email: email,
    );
    return EmailCodeChallenge(tokenId: token.$id, email: email);
  });

  @override
  Future<AuthUser> verifyEmailCode(EmailCodeChallenge challenge, String code) =>
      _guard(() async {
        await _closeStaleSession();
        await _account.createSession(tokenId: challenge.tokenId, secret: code);
        return _user(await _account.get());
      });

  @override
  Future<AuthUser> signInWith(SocialProvider provider) => switch (provider) {
    SocialProvider.google => _signInWithGoogle(),
    SocialProvider.apple => _guard(() async {
      await _closeStaleSession();
      await _account.createOAuth2Session(provider: enums.OAuthProvider.apple);
      return _user(await _account.get());
    }),
  };

  /// Native: the device's Google sheet gives an ID token, and Appwrite
  /// verifies it and opens the session (signing up on first use).
  Future<AuthUser> _signInWithGoogle() async {
    final String idToken = await _google.idToken();
    return _guard(() async {
      await _closeStaleSession();
      await _account.createIdTokenSession(
        provider: enums.IdTokenProvider.google,
        idToken: idToken,
      );
      return _user(await _account.get());
    });
  }

  @override
  Future<void> signOut() => _guard(() async {
    await _google.signOut();
    try {
      await _account.deleteSession(sessionId: 'current');
    } on AppwriteException catch (error) {
      if (error.code != 401) rethrow;
    }
  });

  @override
  Future<String> apiToken() =>
      _guard(() async => (await _account.createJWT()).jwt);

  @override
  Future<Vehicle?> vehicle() => _guard(() async {
    final Object? stored = (await _account.getPrefs()).data[_vehicleKey];
    return stored is Map ? _vehicleFrom(stored) : null;
  });

  @override
  Future<void> saveVehicle(Vehicle vehicle) => _guard(() async {
    final Map<String, dynamic> prefs = Map<String, dynamic>.of(
      (await _account.getPrefs()).data,
    );
    prefs[_vehicleKey] = <String, Object>{
      'make': vehicle.make,
      'model': vehicle.model,
      'year': vehicle.year,
      'energy': vehicle.energy.name,
      'range': vehicle.range.value,
      'capacity': vehicle.capacity,
      'efficiency': vehicle.efficiency,
      'paint': vehicle.paintArgb,
    };
    await _account.updatePrefs(prefs: prefs);
  });

  /// A session left from an earlier sign-in makes Appwrite refuse a new one.
  Future<void> _closeStaleSession() async {
    try {
      await _account.deleteSession(sessionId: 'current');
    } on AppwriteException {
      // No session: nothing to close.
    }
  }

  static AuthUser _user(models.User user) => AuthUser(
    id: user.$id,
    name: user.name,
    email: user.email,
    hasVehicle: user.prefs.data[_vehicleKey] is Map,
  );

  static Vehicle _vehicleFrom(Map<dynamic, dynamic> map) {
    double number(String key, double fallback) =>
        (map[key] as num?)?.toDouble() ?? fallback;
    return Vehicle(
      make: map['make'] as String? ?? '',
      model: map['model'] as String? ?? '',
      year: (map['year'] as num?)?.toInt() ?? 0,
      energy: EnergySource.values.firstWhere(
        (EnergySource e) => e.name == map['energy'],
        orElse: () => EnergySource.gasoline,
      ),
      range: Kilometers(number('range', 600)),
      capacity: number('capacity', 50),
      efficiency: number('efficiency', 12),
      paintArgb: (map['paint'] as num?)?.toInt() ?? 0xFF2B3A55,
    );
  }

  static Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AppwriteException catch (error) {
      throw _failure(error);
    } on SocketException {
      throw const AuthException(AuthFailure.network);
    } on TimeoutException {
      throw const AuthException(AuthFailure.network);
    } on PlatformException catch (error) {
      // flutter_web_auth_2 reports a closed browser as CANCELED.
      throw AuthException(
        error.code.toUpperCase().contains('CANCEL')
            ? AuthFailure.cancelled
            : AuthFailure.unknown,
        error.message,
      );
    }
  }

  static AuthException _failure(AppwriteException error) {
    final String type = error.type ?? '';
    final AuthFailure failure = switch (type) {
      'user_invalid_credentials' => AuthFailure.invalidCredentials,
      'user_already_exists' ||
      'user_email_already_exists' => AuthFailure.emailTaken,
      'user_password_recently_used' ||
      'password_recently_used' ||
      'password_personal_data' => AuthFailure.weakPassword,
      'user_invalid_token' ||
      'user_session_not_found' => AuthFailure.invalidCode,
      'general_rate_limit_exceeded' => AuthFailure.tooManyAttempts,
      'project_paused' => AuthFailure.unavailable,
      // Email OTP or an OAuth provider not enabled in the console.
      'user_auth_method_unsupported' ||
      'project_provider_disabled' => AuthFailure.unavailable,
      _ when error.code == null => AuthFailure.network,
      _ when (error.code ?? 0) >= 500 => AuthFailure.unavailable,
      _ when type.contains('password') => AuthFailure.weakPassword,
      _ when type.contains('email') => AuthFailure.invalidEmail,
      _ => AuthFailure.unknown,
    };
    return AuthException(failure, error.message);
  }
}
