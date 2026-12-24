import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The traveller's own choices, kept on the device. Reads are synchronous so
/// the first frame already uses them.
abstract interface class PreferenceStore {
  ThemeMode? themeMode();

  Future<void> saveThemeMode(ThemeMode mode);

  /// Pesos per litre (per kWh for electricity) of the energy named [energy]
  /// (`gasoline`, `diesel` or `electric`), if the traveller set it.
  int? energyPrice(String energy);

  Future<void> saveEnergyPrice(String energy, int pesos);

  /// The vehicle's toll category code (`I`, `II`…), if chosen.
  String? tollCategory();

  Future<void> saveTollCategory(String category);

  /// Whether routes should avoid tolls, if chosen.
  bool? avoidTolls();

  Future<void> saveAvoidTolls(bool avoid);
}

final class SharedPreferenceStore implements PreferenceStore {
  const SharedPreferenceStore({required this._preferences});

  final SharedPreferencesWithCache _preferences;

  static const String themeModeKey = 'theme_mode';
  static const String tollCategoryKey = 'toll_category';
  static const String avoidTollsKey = 'avoid_tolls';

  /// One price key per energy source, by its name.
  static const Set<String> energyPriceKeys = <String>{
    'energy_price_gasoline',
    'energy_price_diesel',
    'energy_price_electric',
  };

  /// Every key this store uses, for [SharedPreferencesWithCache.create].
  static const Set<String> keys = <String>{
    themeModeKey,
    tollCategoryKey,
    avoidTollsKey,
    ...energyPriceKeys,
  };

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

  static String _energyPriceKey(String energy) => 'energy_price_$energy';

  @override
  int? energyPrice(String energy) {
    final String key = _energyPriceKey(energy);
    return energyPriceKeys.contains(key) ? _preferences.getInt(key) : null;
  }

  @override
  Future<void> saveEnergyPrice(String energy, int pesos) async {
    final String key = _energyPriceKey(energy);
    // Keys outside the allow list cannot be written.
    if (energyPriceKeys.contains(key)) await _preferences.setInt(key, pesos);
  }

  @override
  String? tollCategory() => _preferences.getString(tollCategoryKey);

  @override
  Future<void> saveTollCategory(String category) =>
      _preferences.setString(tollCategoryKey, category);

  @override
  bool? avoidTolls() => _preferences.getBool(avoidTollsKey);

  @override
  Future<void> saveAvoidTolls(bool avoid) =>
      _preferences.setBool(avoidTollsKey, avoid);
}

/// Keeps choices for this run only, when the device storage cannot open.
final class MemoryPreferenceStore implements PreferenceStore {
  ThemeMode? _themeMode;

  @override
  ThemeMode? themeMode() => _themeMode;

  @override
  Future<void> saveThemeMode(ThemeMode mode) async => _themeMode = mode;

  final Map<String, int> _energyPrices = <String, int>{};
  String? _tollCategory;
  bool? _avoidTolls;

  @override
  int? energyPrice(String energy) => _energyPrices[energy];

  @override
  Future<void> saveEnergyPrice(String energy, int pesos) async =>
      _energyPrices[energy] = pesos;

  @override
  String? tollCategory() => _tollCategory;

  @override
  Future<void> saveTollCategory(String category) async =>
      _tollCategory = category;

  @override
  bool? avoidTolls() => _avoidTolls;

  @override
  Future<void> saveAvoidTolls(bool avoid) async => _avoidTolls = avoid;
}
