part of 'vehicle_editor_cubit.dart';

final class VehicleEditorState extends Equatable {
  const VehicleEditorState({
    this.status = Status.initial,
    this.original,
    required this.year,
    required this.currentYear,
    this.make,
    this.model,
    this.paint = RegisterCubit.defaultPaint,
    this.energy = EnergySource.gasoline,
    this.specs,
    this.capacity,
    this.efficiency,
    this.makes,
    this.popularMakes = const <String>[],
    this.models,
    this.loadingCatalog = false,
    this.specsPending = false,
    this.catalogDown = false,
    this.failure,
  });

  /// Starts from [vehicle], or from scratch without one.
  factory VehicleEditorState.from(Vehicle? vehicle, {int? currentYear}) {
    final int thisYear = currentYear ?? DateTime.now().year;
    if (vehicle == null) {
      return VehicleEditorState(year: thisYear, currentYear: thisYear);
    }
    return VehicleEditorState(
      original: vehicle,
      year: vehicle.year,
      currentYear: thisYear,
      make: vehicle.make,
      model: vehicle.model,
      paint: RegisterCubit.paints.firstWhere(
        (PaintOption paint) => paint.argb == vehicle.paintArgb,
        orElse: () => PaintOption('Actual', vehicle.paintArgb),
      ),
      energy: vehicle.energy,
    );
  }

  final Status status;

  /// The vehicle being edited, if there was one.
  final Vehicle? original;

  final int year;

  /// The year it is now, for the model years offered.
  final int currentYear;

  /// Model years offered, newest first.
  List<int> get years => modelYears(currentYear);

  /// Body colors to pick from, with the vehicle's own first if it is not
  /// one of them.
  List<PaintOption> get paints => <PaintOption>[
    if (!RegisterCubit.paints.contains(paint)) paint,
    ...RegisterCubit.paints,
  ];
  final String? make;
  final String? model;
  final PaintOption paint;
  final EnergySource energy;

  /// What the catalog knows of the chosen model, once picked.
  final CatalogSpecs? specs;

  /// Tank litres (battery kWh) set by the traveller.
  final double? capacity;

  /// km per litre (kWh) set by the traveller.
  final double? efficiency;
  final List<String>? makes;

  /// The makes to list first in the picker.
  final List<String> popularMakes;
  final List<String>? models;
  final bool loadingCatalog;

  /// The chosen model's specifications are being looked up.
  final bool specsPending;

  /// The catalog could not be reached: make and model are typed instead.
  final bool catalogDown;
  final AuthFailure? failure;

  bool get complete =>
      (make?.trim().isNotEmpty ?? false) && (model?.trim().isNotEmpty ?? false);

  bool get saving => status == Status.loading;

  /// Still the vehicle being edited, so its own figures stand.
  bool get _sameVehicle {
    final Vehicle? original = this.original;
    return original != null &&
        specs == null &&
        make?.trim() == original.make &&
        model?.trim() == original.model &&
        energy == original.energy;
  }

  /// The vehicle as edited so far, for the preview and for saving. Figures
  /// the traveller did not set come from the vehicle being edited, the
  /// catalog or what is typical for the energy source.
  Vehicle get draft {
    final EnergySource source = specs?.energy ?? energy;
    final Vehicle? original = _sameVehicle ? this.original : null;
    final double tank =
        capacity ??
        original?.capacity ??
        RegisterCubit.typicalCapacity[source]!;
    final double consumption =
        efficiency ??
        specs?.efficiency ??
        original?.efficiency ??
        RegisterCubit.typicalEfficiency[source]!;
    return Vehicle(
      make: make?.trim() ?? '',
      model: model?.trim() ?? '',
      year: year,
      energy: source,
      range: Kilometers((tank * consumption).roundToDouble()),
      capacity: tank,
      efficiency: double.parse(consumption.toStringAsFixed(1)),
      paintArgb: paint.argb,
    );
  }

  VehicleEditorState copyWith({
    Status? status,
    int? year,
    ValueGetter<String?>? make,
    ValueGetter<String?>? model,
    PaintOption? paint,
    EnergySource? energy,
    ValueGetter<CatalogSpecs?>? specs,
    ValueGetter<double?>? capacity,
    ValueGetter<double?>? efficiency,
    ValueGetter<List<String>?>? makes,
    List<String>? popularMakes,
    ValueGetter<List<String>?>? models,
    bool? loadingCatalog,
    bool? specsPending,
    bool? catalogDown,
    ValueGetter<AuthFailure?>? failure,
  }) => VehicleEditorState(
    status: status ?? this.status,
    original: original,
    year: year ?? this.year,
    currentYear: currentYear,
    make: make == null ? this.make : make(),
    model: model == null ? this.model : model(),
    paint: paint ?? this.paint,
    energy: energy ?? this.energy,
    specs: specs == null ? this.specs : specs(),
    capacity: capacity == null ? this.capacity : capacity(),
    efficiency: efficiency == null ? this.efficiency : efficiency(),
    makes: makes == null ? this.makes : makes(),
    popularMakes: popularMakes ?? this.popularMakes,
    models: models == null ? this.models : models(),
    loadingCatalog: loadingCatalog ?? this.loadingCatalog,
    specsPending: specsPending ?? this.specsPending,
    catalogDown: catalogDown ?? this.catalogDown,
    failure: failure == null ? this.failure : failure(),
  );

  @override
  List<Object?> get props => <Object?>[
    status,
    original,
    year,
    currentYear,
    make,
    model,
    paint,
    energy,
    specs,
    capacity,
    efficiency,
    makes,
    popularMakes,
    models,
    loadingCatalog,
    specsPending,
    catalogDown,
    failure,
  ];
}
