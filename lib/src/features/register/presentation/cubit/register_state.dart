part of 'register_cubit.dart';

enum RegisterStep { account, vehicle }

/// A body color to pick, with its name.
final class PaintOption extends Equatable {
  const PaintOption(this.name, this.argb);

  final String name;
  final int argb;

  @override
  List<Object?> get props => <Object?>[name, argb];
}

final class RegisterState extends Equatable {
  const RegisterState({
    this.step = RegisterStep.account,
    this.name = '',
    this.email = '',
    this.password = '',
    this.showErrors = false,
    this.busy = false,
    this.socialBusy,
    this.ready = false,
    this.failure,
    required this.year,
    required this.currentYear,
    this.make,
    this.model,
    this.paint = RegisterCubit.defaultPaint,
    this.energy = EnergySource.gasoline,
    this.specs,
    this.makes,
    this.popularMakes = const <String>[],
    this.models,
    this.loadingCatalog = false,
    this.catalogDown = false,
  });

  final RegisterStep step;
  final String name;
  final String email;
  final String password;
  final bool showErrors;
  final bool busy;

  /// The provider whose sign-up sheet is open.
  final SocialProvider? socialBusy;

  /// Signed up with a provider whose account already has a vehicle: nothing
  /// left to set up.
  final bool ready;
  final AuthFailure? failure;

  final int year;

  /// The year it is now, for the model years offered.
  final int currentYear;

  /// Model years offered, newest first.
  List<int> get years => modelYears(currentYear);
  final String? make;
  final String? model;
  final PaintOption paint;
  final EnergySource energy;

  /// What the catalog knows of the chosen model, once picked.
  final CatalogSpecs? specs;
  final List<String>? makes;

  /// The makes to list first in the picker.
  final List<String> popularMakes;
  final List<String>? models;
  final bool loadingCatalog;

  /// The catalog could not be reached: make and model are typed instead.
  final bool catalogDown;

  List<PasswordRule> get unmetRules => AuthUsecase.unmetRules(password);
  bool get accountValid =>
      name.trim().isNotEmpty &&
      AuthUsecase.isEmail(email) &&
      unmetRules.isEmpty;

  String? get nameError =>
      showErrors && name.trim().isEmpty ? 'Escribe tu nombre' : null;
  String? get emailError => showErrors && !AuthUsecase.isEmail(email)
      ? 'Escribe un correo válido'
      : null;

  bool get vehicleComplete =>
      (make?.trim().isNotEmpty ?? false) && (model?.trim().isNotEmpty ?? false);

  /// The vehicle as chosen so far, for the preview and for saving. Figures
  /// the catalog does not give are typical for the energy source.
  Vehicle get draft {
    final EnergySource source = specs?.energy ?? energy;
    final double efficiency =
        specs?.efficiency ?? RegisterCubit.typicalEfficiency[source]!;
    final double capacity = RegisterCubit.typicalCapacity[source]!;
    return Vehicle(
      make: make?.trim() ?? '',
      model: model?.trim() ?? '',
      year: year,
      energy: source,
      range: Kilometers((capacity * efficiency).roundToDouble()),
      capacity: capacity,
      efficiency: double.parse(efficiency.toStringAsFixed(1)),
      paintArgb: paint.argb,
    );
  }

  RegisterState copyWith({
    RegisterStep? step,
    String? name,
    String? email,
    String? password,
    bool? showErrors,
    bool? busy,
    SocialProvider? Function()? socialBusy,
    bool? ready,
    AuthFailure? Function()? failure,
    int? year,
    String? Function()? make,
    String? Function()? model,
    PaintOption? paint,
    EnergySource? energy,
    CatalogSpecs? Function()? specs,
    List<String>? Function()? makes,
    List<String>? popularMakes,
    List<String>? Function()? models,
    bool? loadingCatalog,
    bool? catalogDown,
  }) => RegisterState(
    step: step ?? this.step,
    name: name ?? this.name,
    email: email ?? this.email,
    password: password ?? this.password,
    showErrors: showErrors ?? this.showErrors,
    busy: busy ?? this.busy,
    socialBusy: socialBusy == null ? this.socialBusy : socialBusy(),
    ready: ready ?? this.ready,
    failure: failure == null ? this.failure : failure(),
    year: year ?? this.year,
    currentYear: currentYear,
    make: make == null ? this.make : make(),
    model: model == null ? this.model : model(),
    paint: paint ?? this.paint,
    energy: energy ?? this.energy,
    specs: specs == null ? this.specs : specs(),
    makes: makes == null ? this.makes : makes(),
    popularMakes: popularMakes ?? this.popularMakes,
    models: models == null ? this.models : models(),
    loadingCatalog: loadingCatalog ?? this.loadingCatalog,
    catalogDown: catalogDown ?? this.catalogDown,
  );

  @override
  List<Object?> get props => <Object?>[
    step,
    name,
    email,
    password,
    showErrors,
    busy,
    socialBusy,
    ready,
    failure,
    year,
    currentYear,
    make,
    model,
    paint,
    energy,
    specs,
    makes,
    popularMakes,
    models,
    loadingCatalog,
    catalogDown,
  ];
}
