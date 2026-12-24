import 'package:roadway/src/features/profile/domain/entity/travel_preferences.dart';
import 'package:roadway/src/features/profile/domain/repository/travel_preferences_repository.dart';

/// Reads and saves the traveller's [TravelPreferences], keeping typed
/// prices within sensible bounds.
class TravelPreferencesUsecase {
  const TravelPreferencesUsecase({required this._repository});

  final TravelPreferencesRepository _repository;

  /// Whether [pesos] is a believable price for a litre or a kWh.
  static bool isValidPrice(int pesos) =>
      pesos >= TravelPreferences.minimumPrice &&
      pesos <= TravelPreferences.maximumPrice;

  TravelPreferences read() => _repository.read();

  Future<void> save(TravelPreferences preferences) =>
      _repository.save(preferences);
}
