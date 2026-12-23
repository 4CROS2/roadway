import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/domain/usecase/auth_usecase.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';

part 'login_state.dart';

/// The sign-in form: email and password, a one-time code by email, or
/// Apple and Google. On success it hands the user to [SessionCubit], and the
/// router takes the traveller in.
class LoginCubit extends Cubit<LoginState> {
  new({required this._usecase, required this._session})
    : super(const LoginState());

  final AuthUsecase _usecase;
  final SessionCubit _session;

  static const int codeLength = 6;

  void emailChanged(String value) =>
      emit(state.copyWith(email: value, failure: () => null));

  void passwordChanged(String value) =>
      emit(state.copyWith(password: value, failure: () => null));

  void codeChanged(String value) {
    emit(state.copyWith(code: value, failure: () => null));
    if (value.length == codeLength) verifyCode();
  }

  void useCode() =>
      emit(state.copyWith(method: LoginMethod.code, failure: () => null));

  void usePassword() => emit(
    state.copyWith(
      method: LoginMethod.password,
      challenge: () => null,
      code: '',
      failure: () => null,
    ),
  );

  /// Back from the code step to change the email.
  void changeEmail() => emit(
    state.copyWith(challenge: () => null, code: '', failure: () => null),
  );

  Future<void> signIn() async {
    emit(state.copyWith(showErrors: true));
    if (!state.emailValid || state.password.isEmpty) return;
    await _run(
      LoginAction.password,
      () => _usecase.signIn(state.email, state.password),
    );
  }

  Future<void> sendCode() async {
    emit(state.copyWith(showErrors: true));
    if (!state.emailValid) return;
    emit(state.copyWith(busy: () => LoginAction.sendCode, failure: () => null));
    try {
      final EmailCodeChallenge challenge = await _usecase.sendCode(state.email);
      emit(state.copyWith(challenge: () => challenge, busy: () => null));
    } on AuthException catch (error) {
      emit(state.copyWith(busy: () => null, failure: () => error.failure));
    }
  }

  Future<void> verifyCode() async {
    final EmailCodeChallenge? challenge = state.challenge;
    if (challenge == null || state.code.length != codeLength) return;
    if (state.busy != null) return;
    await _run(
      LoginAction.verifyCode,
      () => _usecase.verifyCode(challenge, state.code),
      onFailure: () => emit(state.copyWith(code: '')),
    );
  }

  Future<void> signInWith(SocialProvider provider) => _run(
    provider == SocialProvider.apple ? LoginAction.apple : LoginAction.google,
    () => _usecase.signInWith(provider),
  );

  Future<void> _run(
    LoginAction action,
    Future<AuthUser> Function() call, {
    void Function()? onFailure,
  }) async {
    emit(state.copyWith(busy: () => action, failure: () => null));
    try {
      final AuthUser user = await call();
      emit(state.copyWith(busy: () => null));
      _session.signedIn(user);
    } on AuthException catch (error) {
      emit(
        state.copyWith(
          busy: () => null,
          // Closing the provider's sheet is not an error worth showing.
          failure: () =>
              error.failure == AuthFailure.cancelled ? null : error.failure,
        ),
      );
      onFailure?.call();
    }
  }
}
