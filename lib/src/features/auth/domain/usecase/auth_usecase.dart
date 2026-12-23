import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// What the sign-in and sign-up forms need: validation rules and the calls
/// behind them.
class AuthUsecase {
  const new({required this._repository});

  final AuthRepository _repository;

  static const int minimumPasswordLength = 8;
  static final RegExp _email = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

  static bool isEmail(String value) => _email.hasMatch(value.trim());

  /// Problems with [password], empty when it is acceptable.
  static List<PasswordRule> unmetRules(String password) => <PasswordRule>[
    if (password.length < minimumPasswordLength) PasswordRule.length,
    if (!password.contains(RegExp(r'[A-Za-z]')) ||
        !password.contains(RegExp(r'[0-9]')))
      PasswordRule.lettersAndDigits,
  ];

  Future<AuthUser?> currentUser() => _repository.currentUser();

  Future<AuthUser> signIn(String email, String password) =>
      _repository.signInWithPassword(email: email.trim(), password: password);

  Future<AuthUser> signUp(String name, String email, String password) =>
      _repository.signUp(
        name: name.trim(),
        email: email.trim(),
        password: password,
      );

  Future<EmailCodeChallenge> sendCode(String email) =>
      _repository.sendEmailCode(email.trim());

  Future<AuthUser> verifyCode(EmailCodeChallenge challenge, String code) =>
      _repository.verifyEmailCode(challenge, code.trim());

  Future<AuthUser> signInWith(SocialProvider provider) =>
      _repository.signInWith(provider);

  Future<void> signOut() => _repository.signOut();

  Future<Vehicle?> vehicle() => _repository.vehicle();

  Future<void> saveVehicle(Vehicle vehicle) => _repository.saveVehicle(vehicle);
}

enum PasswordRule { length, lettersAndDigits }
