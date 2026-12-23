import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meta/meta.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/domain/usecase/auth_usecase.dart';

part 'session_state.dart';

/// Whether someone is signed in. The router follows it to keep the app
/// behind the login.
class SessionCubit extends Cubit<SessionState> {
  new({required this._usecase}) : super(const SessionChecking());

  final AuthUsecase _usecase;

  /// Restores the stored session, if any. Offline with a session the
  /// traveller would rather wait than be signed out, so a network failure
  /// keeps checking state until [check] runs again.
  Future<void> check() async {
    try {
      final AuthUser? user = await _usecase.currentUser();
      emit(user == null ? const SignedOut() : SignedIn(user));
    } on AuthException catch (error) {
      if (error.failure != AuthFailure.network) emit(const SignedOut());
    }
  }

  void signedIn(AuthUser user) => emit(SignedIn(user));

  /// Marks that the traveller saved a vehicle, without asking the server.
  void vehicleSaved() {
    final SessionState current = state;
    if (current is SignedIn) {
      final AuthUser user = current.user;
      emit(
        SignedIn(
          AuthUser(
            id: user.id,
            name: user.name,
            email: user.email,
            hasVehicle: true,
          ),
        ),
      );
    }
  }

  Future<void> signOut() async {
    try {
      await _usecase.signOut();
    } on AuthException {
      // Signed out locally either way.
    }
    emit(const SignedOut());
  }
}
