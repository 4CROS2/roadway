import 'package:roadway/src/core/state/status.dart';
import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/state/value_getter.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/profile/domain/usecase/profile_usecase.dart';

part 'profile_name_state.dart';

/// Renaming the account from the profile. On success the session carries
/// the new name, so every greeting updates.
class ProfileNameCubit extends Cubit<ProfileNameState> {
  ProfileNameCubit({
    required this._usecase,
    required this._session,
    required String initialName,
  }) : super(ProfileNameState(name: initialName, initialName: initialName));

  final ProfileUsecase _usecase;
  final SessionCubit _session;

  void nameChanged(String value) => emit(
    state.copyWith(name: value, status: Status.initial, failure: () => null),
  );

  /// Saves the name; the status says how it went ([Status.ready]
  /// also when the name was left as it was).
  Future<void> save() async {
    if (state.status == Status.loading) return;
    if (!state.valid) {
      emit(state.copyWith(showErrors: true));
      return;
    }
    if (!state.changed) {
      emit(state.copyWith(status: Status.ready));
      return;
    }
    emit(state.copyWith(status: Status.loading, failure: () => null));
    try {
      final AuthUser user = await _usecase.rename(state.name);
      _session.signedIn(user);
      emit(state.copyWith(status: Status.ready));
    } on AuthException catch (error) {
      emit(
        state.copyWith(status: Status.failure, failure: () => error.failure),
      );
    }
  }
}
