import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/theme.dart';
import 'package:roadway/src/features/app/domain/entity/app_configuration.dart';
import 'package:roadway/src/features/app/domain/entity/user_preference.dart';
import 'package:roadway/src/features/app/domain/usecase/app_usecase.dart';

part 'app_state.dart';

class AppCubit extends Cubit<AppState> {
  new({required this._usecase})
    : super(
        AppState(
          appConfiguration: AppConfiguration.empty().copyWith(
            userPreference: const UserPreference.empty().copyWith(
              themeMode: _usecase.storedThemeMode(),
            ),
          ),
        ),
      ) {
    watchAppConfiguration();
  }
  final AppUsecase _usecase;

  StreamSubscription<AppConfiguration>? _appConfigurationSubscription;

  void watchAppConfiguration() {
    _appConfigurationSubscription = _usecase.watchAppConfiguration().listen(
      _onSuccess,
      onError: _onError,
    );
  }

  void _onSuccess(AppConfiguration configuration) {
    emit(
      state.copyWith(
        appConfiguration: configuration.copyWith(
          lightRemoteColors: configuration.lightRemoteColors,
          darkRemoteColors: configuration.darkRemoteColors,
          // The theme is the traveller's, chosen on this device: the remote
          // configuration does not override it.
          userPreference: configuration.userPreference.copyWith(
            themeMode: state.themeMode,
          ),
        ),
      ),
    );
  }

  /// Applies a theme mode chosen by the traveller.
  void changeThemeMode(ThemeMode themeMode) {
    if (themeMode == state.themeMode) return;
    _updatePreference(
      state.appConfiguration.userPreference.copyWith(themeMode: themeMode),
    );
    unawaited(_usecase.saveThemeMode(themeMode));
  }

  /// Applies a language chosen by the traveller, as an ISO 639-1 code.
  void changeLanguage(String languageCode) {
    _updatePreference(
      state.appConfiguration.userPreference.copyWith(
        languageCode: languageCode,
      ),
    );
  }

  void _updatePreference(UserPreference preference) {
    emit(
      state.copyWith(
        appConfiguration: state.appConfiguration.copyWith(
          userPreference: preference,
        ),
      ),
    );
  }

  void _onError(Object error) {
    //print(error);
  }

  void cancelWatchAppConfiguration() {
    _appConfigurationSubscription?.cancel();
    _appConfigurationSubscription = null;
  }

  @override
  Future<void> close() {
    cancelWatchAppConfiguration();
    return super.close();
  }
}
