part of 'login_cubit.dart';

/// How the traveller is signing in.
enum LoginMethod { password, code }

/// What is in progress, so only that control shows a spinner.
enum LoginAction { password, sendCode, verifyCode, apple, google }

final class LoginState extends Equatable {
  const LoginState({
    this.method = LoginMethod.password,
    this.email = '',
    this.password = '',
    this.code = '',
    this.challenge,
    this.busy,
    this.failure,
    this.showErrors = false,
  });

  final LoginMethod method;
  final String email;
  final String password;
  final String code;

  /// Set once a code was sent: the form then asks for it.
  final EmailCodeChallenge? challenge;
  final LoginAction? busy;
  final AuthFailure? failure;

  /// Field errors show after the first attempt, not while typing.
  final bool showErrors;

  bool get emailValid => AuthUsecase.isEmail(email);
  bool get awaitingCode => challenge != null;

  String? get emailError =>
      showErrors && !emailValid ? 'Escribe un correo válido' : null;
  String? get passwordError =>
      showErrors && password.isEmpty ? 'Escribe tu contraseña' : null;

  LoginState copyWith({
    LoginMethod? method,
    String? email,
    String? password,
    String? code,
    EmailCodeChallenge? Function()? challenge,
    LoginAction? Function()? busy,
    AuthFailure? Function()? failure,
    bool? showErrors,
  }) => LoginState(
    method: method ?? this.method,
    email: email ?? this.email,
    password: password ?? this.password,
    code: code ?? this.code,
    challenge: challenge == null ? this.challenge : challenge(),
    busy: busy == null ? this.busy : busy(),
    failure: failure == null ? this.failure : failure(),
    showErrors: showErrors ?? this.showErrors,
  );

  @override
  List<Object?> get props => <Object?>[
    method,
    email,
    password,
    code,
    challenge,
    busy,
    failure,
    showErrors,
  ];
}
