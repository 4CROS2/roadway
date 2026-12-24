import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/features/profile/domain/entity/travel_preferences.dart';
import 'package:roadway/src/features/profile/domain/usecase/travel_preferences_usecase.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

part 'travel_preferences_state.dart';

/// The traveller's [TravelPreferences], for the profile to edit and for the
/// planner to read (`sl<TravelPreferencesCubit>().state.preferences`).
///
/// Changes apply at once and are saved on the device in the background.
class TravelPreferencesCubit extends Cubit<TravelPreferencesState> {
  TravelPreferencesCubit({required TravelPreferencesUsecase usecase})
    : _usecase = usecase,
      super(TravelPreferencesState(preferences: usecase.read()));

  final TravelPreferencesUsecase _usecase;

  /// Sets what a litre (or kWh) of [energy] costs. Returns false, changing
  /// nothing but the status, when [pesos] is out of bounds.
  Future<bool> changePrice(EnergySource energy, int pesos) async {
    if (!TravelPreferencesUsecase.isValidPrice(pesos)) {
      emit(state.copyWith(status: TravelPreferencesStatus.invalidPrice));
      return false;
    }
    await _apply(state.preferences.withPrice(energy, pesos));
    return true;
  }

  /// The price is being typed again: a refused one is no longer shown.
  void priceEdited() {
    if (state.status == TravelPreferencesStatus.invalidPrice) {
      emit(state.copyWith(status: TravelPreferencesStatus.ready));
    }
  }

  /// Back to the reference price for [energy].
  Future<void> resetPrice(EnergySource energy) => _apply(
    state.preferences.withPrice(
      energy,
      TravelPreferences.defaultPesosFor(energy),
    ),
  );

  Future<void> changeTollCategory(TollCategory category) =>
      _apply(state.preferences.copyWith(tollCategory: category));

  Future<void> changeAvoidTolls(bool avoid) =>
      _apply(state.preferences.copyWith(avoidTolls: avoid));

  Future<void> _apply(TravelPreferences preferences) async {
    if (preferences == state.preferences) {
      emit(state.copyWith(status: TravelPreferencesStatus.ready));
      return;
    }
    emit(
      state.copyWith(
        preferences: preferences,
        status: TravelPreferencesStatus.saving,
      ),
    );
    try {
      await _usecase.save(preferences);
      emit(state.copyWith(status: TravelPreferencesStatus.ready));
    } on Exception {
      // Still applies for this run; it just will not survive a restart.
      emit(state.copyWith(status: TravelPreferencesStatus.failure));
    }
  }
}
