import 'package:equatable/equatable.dart';

/// The signed-in traveller.
final class AuthUser extends Equatable {
  const AuthUser({
    required this.id,
    required this.name,
    required this.email,
    this.hasVehicle = false,
  });

  final String id;
  final String name;
  final String email;

  /// Whether the traveller already saved a vehicle.
  final bool hasVehicle;

  /// First name, for greetings.
  String get firstName {
    final String trimmed = name.trim();
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  @override
  List<Object?> get props => <Object?>[id, name, email, hasVehicle];
}

/// Why an authentication step failed, in terms the screens can explain.
enum AuthFailure {
  invalidCredentials,
  emailTaken,
  weakPassword,
  invalidEmail,
  invalidCode,
  tooManyAttempts,
  cancelled,
  network,

  /// The auth service is down or paused: nothing the traveller can fix.
  unavailable,
  unknown,
}

/// A failure carried as an exception through the data layer.
final class AuthException implements Exception {
  const AuthException(this.failure, [this.detail]);

  final AuthFailure failure;
  final String? detail;

  @override
  String toString() =>
      'AuthException($failure${detail == null ? '' : ': $detail'})';
}

/// External identity providers.
enum SocialProvider { apple, google }

/// A code sent by email: its token id is needed to verify it.
final class EmailCodeChallenge extends Equatable {
  const EmailCodeChallenge({required this.tokenId, required this.email});

  final String tokenId;
  final String email;

  @override
  List<Object?> get props => <Object?>[tokenId, email];
}
