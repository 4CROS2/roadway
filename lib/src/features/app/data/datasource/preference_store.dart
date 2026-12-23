import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The traveller's own choices, kept on the device. Reads are synchronous so
/// the first frame already uses them.
abstract interface class PreferenceStore {
  ThemeMode? themeMode();

  Future<void> saveThemeMode(ThemeMode mode);
}

final class SharedPreferenceStore implements PreferenceStore {
  const SharedPreferenceStore({required this._preferences});

  final SharedPreferencesWithCache _preferences;

  static const String themeModeKey = 'theme_mode';

  /// Every key this store uses, for [SharedPreferencesWithCache.create].
  static const Set<String> keys = <String>{themeModeKey};

  static Future<SharedPreferencesWithCache> open() =>
      SharedPreferencesWithCache.create(
        cacheOptions: const SharedPreferencesWithCacheOptions(allowList: keys),
      );

  @override
  ThemeMode? themeMode() => switch (_preferences.getString(themeModeKey)) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    'system' => ThemeMode.system,
    _ => null,
  };

  @override
  Future<void> saveThemeMode(ThemeMode mode) =>
      _preferences.setString(themeModeKey, mode.name);
}

/// Keeps choices for this run only, when the device storage cannot open.
final class MemoryPreferenceStore implements PreferenceStore {
  ThemeMode? _themeMode;

  @override
  ThemeMode? themeMode() => _themeMode;

  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _themeMode = mode;
}
