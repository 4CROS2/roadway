import 'package:roadway/src/core/state/status.dart';

import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/state/value_getter.dart';
import 'package:replay_bloc/replay_bloc.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/profile/domain/usecase/profile_usecase.dart';
import 'package:roadway/src/features/profile/presentation/cubit/profile_cubit.dart';
import 'package:roadway/src/features/register/presentation/cubit/register_cubit.dart';
import 'package:roadway/src/features/vehicle/domain/entity/catalog_vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/entity/model_years.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/repository/vehicle_catalog_repository.dart';

part 'vehicle_editor_state.dart';

/// Adds or changes the traveller's vehicle from the profile: the same
/// catalog, colors and typical figures as sign-up, plus fine-tuning of the
/// tank and consumption.
///
/// The traveller's choices can be undone and redone ([undo], [redo]); the
/// catalog loading around them is not part of that history.
class VehicleEditorCubit extends ReplayCubit<VehicleEditorState> {
  VehicleEditorCubit({
    required this._usecase,
    required this._catalog,
    required this._session,
    required this._profile,
    Vehicle? original,
    int? currentYear,
  }) : super(
         VehicleEditorState.from(original, currentYear: currentYear),
         limit: 50,
       );

  final ProfileUsecase _usecase;
  final VehicleCatalogRepository _catalog;
  final SessionCubit _session;
  final ProfileCubit _profile;

  /// Undo and redo only land on settled states: editing, with the catalog
  /// lists and the chosen model's specs already in. The loading steps in
  /// between are skipped over.
  @override
  bool shouldReplay(VehicleEditorState state) =>
      state.status == Status.initial &&
      !state.loadingCatalog &&
      !state.specsPending &&
      (state.catalogDown ||
          (state.makes != null &&
              (state.make == null ||
                  state.make!.isEmpty ||
                  state.models != null)));

  /// Tank litres (battery kWh) offered, and their step.
  static const double minimumCapacity = 10;
  static const double maximumCapacity = 200;
  static const double capacityStep = 1;

  /// km per litre (kWh) offered, and their step.
  static const double minimumEfficiency = 2;
  static const double maximumEfficiency = 40;
  static const double efficiencyStep = 0.5;

  /// Loads the makes, and the models of the vehicle being edited.
  Future<void> start() async {
    emit(state.copyWith(loadingCatalog: true));
    try {
      final List<String> makes = await _catalog.makes();
      final List<String> popular = await _catalog.popularMakes();
      emit(
        state.copyWith(
          makes: () => makes,
          popularMakes: popular,
          loadingCatalog: false,
          catalogDown: makes.isEmpty,
        ),
      );
    } on CatalogUnavailable {
      emit(state.copyWith(loadingCatalog: false, catalogDown: true));
      return;
    }
    final String? make = state.make;
    if (make != null && make.isNotEmpty) await _loadModels(make);
  }

  void yearChosen(int year) {
    if (year == state.year) return;
    emit(
      state.copyWith(
        year: year,
        model: () => null,
        models: () => null,
        specs: () => null,
        specsPending: false,
        capacity: () => null,
        efficiency: () => null,
      ),
    );
    final String? make = state.make;
    if (make != null && !state.catalogDown) unawaited(_loadModels(make));
  }

  void makeChosen(String make) {
    emit(
      state.copyWith(
        make: () => make,
        model: () => null,
        models: () => null,
        specs: () => null,
        specsPending: false,
        capacity: () => null,
        efficiency: () => null,
      ),
    );
    if (!state.catalogDown) unawaited(_loadModels(make));
  }

  Future<void> _loadModels(String make) async {
    emit(state.copyWith(loadingCatalog: true));
    try {
      final List<String> models = await _catalog.models(
        make: make,
        year: state.year,
      );
      if (state.make != make) return;
      emit(state.copyWith(models: () => models, loadingCatalog: false));
    } on CatalogUnavailable {
      emit(state.copyWith(loadingCatalog: false, catalogDown: true));
    }
  }

  Future<void> modelChosen(String model) async {
    final String? make = state.make;
    final bool lookUp = make != null && !state.catalogDown;
    emit(
      state.copyWith(
        model: () => model,
        specs: () => null,
        capacity: () => null,
        efficiency: () => null,
        specsPending: lookUp,
      ),
    );
    if (lookUp) await _loadSpecs(make, model);
  }

  Future<void> _loadSpecs(String make, String model) async {
    try {
      final CatalogSpecs? specs = await _catalog.specs(
        make: make,
        model: model,
        year: state.year,
      );
      if (state.make != make || state.model != model) return;
      emit(
        state.copyWith(
          specs: () => specs,
          energy: specs?.energy ?? state.energy,
          specsPending: false,
        ),
      );
    } on CatalogUnavailable {
      // Typical figures stand in until the catalog answers.
      if (state.make == make && state.model == model) {
        emit(state.copyWith(specsPending: false));
      }
    }
  }

  /// Typed while the catalog is down; keeps the model as typed.
  void makeTyped(String make) => emit(state.copyWith(make: () => make));

  /// Typed while the catalog is down.
  void modelTyped(String model) => emit(state.copyWith(model: () => model));

  void paintChosen(PaintOption paint) => emit(state.copyWith(paint: paint));

  void energyChosen(EnergySource energy) {
    if (energy == state.energy) return;
    emit(
      state.copyWith(
        energy: energy,
        capacity: () => null,
        efficiency: () => null,
      ),
    );
  }

  /// Steps the tank (battery) size by [steps] of [capacityStep].
  void adjustCapacity(int steps) {
    final double next = (state.draft.capacity + steps * capacityStep).clamp(
      minimumCapacity,
      maximumCapacity,
    );
    emit(state.copyWith(capacity: () => next));
  }

  /// Steps the consumption by [steps] of [efficiencyStep].
  void adjustEfficiency(int steps) {
    final double next = (state.draft.efficiency + steps * efficiencyStep).clamp(
      minimumEfficiency,
      maximumEfficiency,
    );
    emit(state.copyWith(efficiency: () => next));
  }

  /// Saves the vehicle to the account. The status says how it went.
  Future<void> save() async {
    if (!state.complete || state.status == Status.loading) {
      return;
    }
    emit(state.copyWith(status: Status.loading, failure: () => null));
    final Vehicle vehicle = state.draft;
    try {
      await _usecase.saveVehicle(vehicle);
      _session.vehicleSaved();
      _profile.vehicleSaved(vehicle);
      emit(state.copyWith(status: Status.ready));
    } on AuthException catch (error) {
      emit(
        state.copyWith(status: Status.failure, failure: () => error.failure),
      );
    }
  }
}
