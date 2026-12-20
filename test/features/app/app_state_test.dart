import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/features/app/domain/entity/app_configuration.dart';
import 'package:roadway/src/features/app/domain/entity/user_preference.dart';
import 'package:roadway/src/features/app/presentation/cubit/app_cubit.dart';

AppState withPreference(UserPreference preference) => AppState(
  appConfiguration: const AppConfiguration.empty().copyWith(
    userPreference: preference,
  ),
);

void main() {
  test('reads theme mode and locale from the user preference', () {
    final AppState state = withPreference(
      const UserPreference(
        themeMode: ThemeMode.dark,
        notificationsEnabled: true,
        languageCode: 'en',
      ),
    );

    expect(state.themeMode, ThemeMode.dark);
    expect(state.locale, const Locale('en'));
  });

  test('falls back to the first supported locale', () {
    final AppState state = withPreference(
      const UserPreference(
        themeMode: ThemeMode.light,
        notificationsEnabled: true,
        languageCode: 'xx',
      ),
    );

    expect(state.locale, AppState.supportedLocales.first);
  });

  test('keeps the built themes when only the preference changes', () {
    final AppState state = AppState();
    final AppState next = state.copyWith(
      appConfiguration: state.appConfiguration.copyWith(
        userPreference: const UserPreference(
          themeMode: ThemeMode.dark,
          notificationsEnabled: false,
          languageCode: 'es',
        ),
      ),
    );

    expect(identical(next.lightTheme, state.lightTheme), isTrue);
    expect(identical(next.darkTheme, state.darkTheme), isTrue);
  });
}
