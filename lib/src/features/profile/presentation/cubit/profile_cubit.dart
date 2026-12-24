import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show ValueGetter;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/profile/domain/usecase/profile_usecase.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

part 'profile_state.dart';

/// The profile of whoever is signed in: their vehicle and the app's version.
/// Follows the session, so a new sign-in loads that account's vehicle.
class ProfileCubit extends Cubit<ProfileState> {
  ProfileCubit({required this._usecase, required SessionCubit session})
    : super(const ProfileState()) {
    _session = session.stream.listen(_onSession);
    _onSession(session.state);
  }

  final ProfileUsecase _usecase;
  late final StreamSubscription<SessionState> _session;
  String? _userId;

  void _onSession(SessionState session) {
    final String? userId = session is SignedIn ? session.user.id : null;
    if (userId == _userId) return;
    _userId = userId;
    if (userId == null) {
      emit(ProfileState(version: state.version));
    } else {
      unawaited(load());
    }
  }

  /// Loads the vehicle and, once, the app's version.
  Future<void> load() async {
    emit(state.copyWith(status: ProfileStatus.loading));
    if (state.version == null) unawaited(_loadVersion());
    final String? userId = _userId;
    try {
      final Vehicle? vehicle = await _usecase.vehicle();
      // A newer sign-in started its own load.
      if (userId != _userId || isClosed) return;
      emit(
        state.copyWith(
          status: ProfileStatus.loaded,
          vehicle: () => vehicle,
          failure: () => null,
        ),
      );
    } on AuthException catch (error) {
      if (userId != _userId || isClosed) return;
      emit(
        state.copyWith(
          status: ProfileStatus.failure,
          failure: () => error.failure,
        ),
      );
    }
  }

  Future<void> _loadVersion() async {
    try {
      final String version = await _usecase.version();
      if (!isClosed) emit(state.copyWith(version: () => version));
    } on Exception {
      // Without platform metadata the version is left out.
    }
  }

  /// Shows a vehicle just saved elsewhere, without asking the server.
  void vehicleSaved(Vehicle vehicle) => emit(
    state.copyWith(
      status: ProfileStatus.loaded,
      vehicle: () => vehicle,
      failure: () => null,
    ),
  );

  @override
  Future<void> close() async {
    await _session.cancel();
    return super.close();
  }
}
