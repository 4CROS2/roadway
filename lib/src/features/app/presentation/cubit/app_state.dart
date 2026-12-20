part of 'app_cubit.dart';

@immutable
class AppState {
  AppState({
    this.appConfiguration = const .empty(),
    ThemeData? lightTheme,
    ThemeData? darkTheme,
  }) : lightTheme =
           lightTheme ??
           LightTheme.fromRemoteColors(appConfiguration.lightRemoteColors),
       darkTheme =
           darkTheme ??
           DarkTheme.fromRemoteColors(appConfiguration.darkRemoteColors);

  /// Locales the app ships copy for.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('es'),
    Locale('en'),
  ];

  final AppConfiguration appConfiguration;

  /// Built once per configuration, not on every rebuild.
  final ThemeData lightTheme;
  final ThemeData darkTheme;

  ThemeMode get themeMode => appConfiguration.userPreference.themeMode;

  Locale get locale {
    final Locale preferred = Locale(
      appConfiguration.userPreference.languageCode,
    );
    return supportedLocales.contains(preferred)
        ? preferred
        : supportedLocales.first;
  }

  AppState copyWith({AppConfiguration? appConfiguration}) {
    final AppConfiguration next = appConfiguration ?? this.appConfiguration;
    final bool sameColors =
        next.lightRemoteColors == this.appConfiguration.lightRemoteColors &&
        next.darkRemoteColors == this.appConfiguration.darkRemoteColors;
    return AppState(
      appConfiguration: next,
      lightTheme: sameColors ? lightTheme : null,
      darkTheme: sameColors ? darkTheme : null,
    );
  }
}
