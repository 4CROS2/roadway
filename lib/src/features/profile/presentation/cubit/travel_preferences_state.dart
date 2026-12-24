part of 'travel_preferences_cubit.dart';

enum TravelPreferencesStatus {
  ready,
  saving,

  /// A typed price was out of bounds and was not applied.
  invalidPrice,

  /// The last change could not be saved on the device.
  failure,
}

final class TravelPreferencesState extends Equatable {
  const TravelPreferencesState({
    this.status = TravelPreferencesStatus.ready,
    this.preferences = const TravelPreferences(),
  });

  final TravelPreferencesStatus status;
  final TravelPreferences preferences;

  TravelPreferencesState copyWith({
    TravelPreferencesStatus? status,
    TravelPreferences? preferences,
  }) => TravelPreferencesState(
    status: status ?? this.status,
    preferences: preferences ?? this.preferences,
  );

  @override
  List<Object?> get props => <Object?>[status, preferences];
}
