import 'package:roadway/src/features/profile/domain/entity/travel_preferences.dart';

/// Where the traveller's [TravelPreferences] are kept. Reads are synchronous
/// so screens start with them.
abstract interface class TravelPreferencesRepository {
  /// The saved preferences, with defaults for what was never set.
  TravelPreferences read();

  Future<void> save(TravelPreferences preferences);
}
