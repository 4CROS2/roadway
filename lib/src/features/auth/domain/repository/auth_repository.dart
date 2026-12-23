import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// Account and session operations. Failures are thrown as [AuthException].
abstract interface class AuthRepository {
  /// The user of the current session, or null without one.
  Future<AuthUser?> currentUser();

  Future<AuthUser> signInWithPassword({
    required String email,
    required String password,
  });

  /// Creates the account and opens its session.
  Future<AuthUser> signUp({
    required String name,
    required String email,
    required String password,
  });

  /// Sends a one-time code to [email]; creates the account if it is new.
  Future<EmailCodeChallenge> sendEmailCode(String email);

  Future<AuthUser> verifyEmailCode(EmailCodeChallenge challenge, String code);

  Future<AuthUser> signInWith(SocialProvider provider);

  Future<void> signOut();

  /// A short-lived token for the Roadway API.
  Future<String> apiToken();

  /// The traveller's saved vehicle, if any.
  Future<Vehicle?> vehicle();

  Future<void> saveVehicle(Vehicle vehicle);
}
