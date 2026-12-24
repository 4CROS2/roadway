import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/auth/domain/entity/auth_user.dart';
import 'package:roadway/src/features/auth/domain/usecase/auth_usecase.dart';
import 'package:roadway/src/features/auth/presentation/cubit/session_cubit.dart';
import 'package:roadway/src/features/vehicle/domain/entity/catalog_vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/entity/model_years.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/repository/vehicle_catalog_repository.dart';

part 'register_state.dart';

/// Sign-up in two steps: the account, then the traveller's vehicle (picked
/// from the Roadway API catalog, with its 3D preview in the chosen color).
class RegisterCubit extends Cubit<RegisterState> {
  new({
    required this._usecase,
    required this._catalog,
    required this._session,
    int? currentYear,
  }) : super(
         RegisterState(
           year: currentYear ?? DateTime.now().year,
           currentYear: currentYear ?? DateTime.now().year,
         ),
       );

  final AuthUsecase _usecase;
  final VehicleCatalogRepository _catalog;
  final SessionCubit _session;

  static const PaintOption defaultPaint = PaintOption('Azul', 0xFF1D3F8F);

  static const List<PaintOption> paints = <PaintOption>[
    PaintOption('Blanco', 0xFFEDEDEA),
    PaintOption('Plata', 0xFFB4B8BE),
    PaintOption('Grafito', 0xFF4A4F57),
    PaintOption('Negro', 0xFF17191D),
    defaultPaint,
    PaintOption('Rojo', 0xFFA3171E),
    PaintOption('Verde', 0xFF2F5D46),
    PaintOption('Arena', 0xFFC2AE86),
  ];

  /// km per litre (kWh for electric) when the catalog has no figure.
  static const Map<EnergySource, double> typicalEfficiency =
      <EnergySource, double>{
        EnergySource.gasoline: 13,
        EnergySource.diesel: 15,
        EnergySource.hybrid: 20,
        EnergySource.electric: 6.5,
      };

  /// Tank litres (battery kWh) when the catalog has no figure.
  static const Map<EnergySource, double> typicalCapacity =
      <EnergySource, double>{
        EnergySource.gasoline: 50,
        EnergySource.diesel: 55,
        EnergySource.hybrid: 43,
        EnergySource.electric: 60,
      };

  void nameChanged(String value) =>
      emit(state.copyWith(name: value, failure: () => null));

  void emailChanged(String value) =>
      emit(state.copyWith(email: value, failure: () => null));

  void passwordChanged(String value) =>
      emit(state.copyWith(password: value, failure: () => null));

  Future<void> createAccount() async {
    emit(state.copyWith(showErrors: true));
    if (!state.accountValid || state.busy) return;
    emit(state.copyWith(busy: true, failure: () => null));
    try {
      final AuthUser user = await _usecase.signUp(
        state.name,
        state.email,
        state.password,
      );
      _session.signedIn(user);
      emit(state.copyWith(busy: false, step: RegisterStep.vehicle));
      await loadMakes();
    } on AuthException catch (error) {
      emit(state.copyWith(busy: false, failure: () => error.failure));
    }
  }

  /// Sign-up with Apple or Google. The provider gives the name and email;
  /// a returning traveller who already has a vehicle skips its step.
  Future<void> signUpWith(SocialProvider provider) async {
    if (state.busy || state.socialBusy != null) return;
    emit(state.copyWith(socialBusy: () => provider, failure: () => null));
    try {
      final AuthUser user = await _usecase.signInWith(provider);
      _session.signedIn(user);
      if (user.hasVehicle) {
        emit(state.copyWith(socialBusy: () => null, ready: true));
        return;
      }
      emit(state.copyWith(socialBusy: () => null, step: RegisterStep.vehicle));
      await loadMakes();
    } on AuthException catch (error) {
      emit(
        state.copyWith(
          socialBusy: () => null,
          // Closing the provider's sheet is not an error worth showing.
          failure: () =>
              error.failure == AuthFailure.cancelled ? null : error.failure,
        ),
      );
    }
  }

  Future<void> loadMakes() async {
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
    }
  }

  void yearChosen(int year) {
    if (year == state.year) return;
    emit(
      state.copyWith(
        year: year,
        model: () => null,
        models: () => null,
        specs: () => null,
      ),
    );
    final String? make = state.make;
    if (make != null && !state.catalogDown) _loadModels(make);
  }

  void makeChosen(String make) {
    emit(
      state.copyWith(
        make: () => make,
        model: () => null,
        models: () => null,
        specs: () => null,
      ),
    );
    if (!state.catalogDown) _loadModels(make);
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
    emit(state.copyWith(model: () => model, specs: () => null));
    final String? make = state.make;
    if (make == null || state.catalogDown) return;
    try {
      final CatalogSpecs? specs = await _catalog.specs(
        make: make,
        model: model,
        year: state.year,
      );
      if (state.model != model) return;
      emit(
        state.copyWith(
          specs: () => specs,
          energy: specs?.energy ?? state.energy,
        ),
      );
    } on CatalogUnavailable {
      // Typical figures stand in until the catalog answers.
    }
  }

  void paintChosen(PaintOption paint) => emit(state.copyWith(paint: paint));

  void energyChosen(EnergySource energy) =>
      emit(state.copyWith(energy: energy));

  /// Saves the vehicle; [RegisterState.failure] says when it was not.
  Future<void> saveVehicle() async {
    if (!state.vehicleComplete || state.busy) return;
    emit(state.copyWith(busy: true, failure: () => null));
    try {
      await _usecase.saveVehicle(state.draft);
      _session.vehicleSaved();
      emit(state.copyWith(busy: false));
    } on AuthException catch (error) {
      emit(state.copyWith(busy: false, failure: () => error.failure));
    }
  }
}
