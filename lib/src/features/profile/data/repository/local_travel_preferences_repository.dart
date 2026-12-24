import 'package:roadway/src/features/app/data/datasource/preference_store.dart';
import 'package:roadway/src/features/profile/domain/entity/travel_preferences.dart';
import 'package:roadway/src/features/profile/domain/repository/travel_preferences_repository.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// Travel preferences in the device's [PreferenceStore].
final class LocalTravelPreferencesRepository
    implements TravelPreferencesRepository {
  const LocalTravelPreferencesRepository({required this._store});

  final PreferenceStore _store;

  @override
  TravelPreferences read() {
    const TravelPreferences defaults = TravelPreferences();
    return TravelPreferences(
      gasolinePrice:
          _store.energyPrice(EnergySource.gasoline.name) ??
          defaults.gasolinePrice,
      dieselPrice:
          _store.energyPrice(EnergySource.diesel.name) ?? defaults.dieselPrice,
      electricityPrice:
          _store.energyPrice(EnergySource.electric.name) ??
          defaults.electricityPrice,
      tollCategory:
          TollCategory.fromCode(_store.tollCategory()) ?? defaults.tollCategory,
      avoidTolls: _store.avoidTolls() ?? defaults.avoidTolls,
    );
  }

  @override
  Future<void> save(TravelPreferences preferences) async {
    await Future.wait(<Future<void>>[
      _store.saveEnergyPrice(
        EnergySource.gasoline.name,
        preferences.gasolinePrice,
      ),
      _store.saveEnergyPrice(EnergySource.diesel.name, preferences.dieselPrice),
      _store.saveEnergyPrice(
        EnergySource.electric.name,
        preferences.electricityPrice,
      ),
      _store.saveTollCategory(preferences.tollCategory.code),
      _store.saveAvoidTolls(preferences.avoidTolls),
    ]);
  }
}
