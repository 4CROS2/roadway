import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show ValueGetter;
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
    state.copyWith(
      name: value,
      status: ProfileNameStatus.editing,
      failure: () => null,
    ),
  );

  /// Saves the name. Returns whether it was saved (or left as it was).
  Future<bool> save() async {
    if (state.status == ProfileNameStatus.saving) return false;
    if (!state.valid) {
      emit(state.copyWith(showErrors: true));
      return false;
    }
    if (!state.changed) return true;
    emit(state.copyWith(status: ProfileNameStatus.saving, failure: () => null));
    try {
      final AuthUser user = await _usecase.rename(state.name);
      _session.signedIn(user);
      emit(state.copyWith(status: ProfileNameStatus.saved));
      return true;
    } on AuthException catch (error) {
      emit(
        state.copyWith(
          status: ProfileNameStatus.failure,
          failure: () => error.failure,
        ),
      );
      return false;
    }
  }
}
