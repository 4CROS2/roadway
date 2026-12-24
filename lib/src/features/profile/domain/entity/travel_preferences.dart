import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// Colombian toll categories (INVÍAS and ANI concessions use the same
/// scale): what a toll booth charges depends on the vehicle's class and
/// axles.
enum TollCategory {
  i('I', 'Automóviles, camperos y camionetas'),
  ii('II', 'Buses, busetas y camiones de dos ejes'),
  iii('III', 'Camiones de tres y cuatro ejes'),
  iv('IV', 'Camiones de cinco ejes'),
  v('V', 'Camiones de seis ejes o más');

  const TollCategory(this.code, this.description);

  /// The roman numeral printed on toll rate boards.
  final String code;

  /// Which vehicles belong to the category.
  final String description;

  /// The category with [code], or null if there is none.
  static TollCategory? fromCode(String? code) {
    for (final TollCategory category in values) {
      if (category.code == code) return category;
    }
    return null;
  }
}

/// How the traveller wants trips priced and routed: energy prices in
/// Colombian pesos, their toll category and whether to avoid tolls.
///
/// Kept on the device. The planner reads it from `TravelPreferencesCubit`.
final class TravelPreferences extends Equatable {
  const TravelPreferences({
    this.gasolinePrice = defaultGasolinePrice,
    this.dieselPrice = defaultDieselPrice,
    this.electricityPrice = defaultElectricityPrice,
    this.tollCategory = TollCategory.i,
    this.avoidTolls = false,
  });

  /// Pesos per litre of regular gasoline (about 16.000 a gallon).
  static const int defaultGasolinePrice = 4230;

  /// Pesos per litre of diesel (ACPM, about 10.900 a gallon).
  static const int defaultDieselPrice = 2880;

  /// Pesos per kWh at a public charger.
  static const int defaultElectricityPrice = 1200;

  /// Bounds a typed price must fall within, in pesos.
  static const int minimumPrice = 100;
  static const int maximumPrice = 50000;

  static const String currency = 'COP';

  /// Pesos per litre of gasoline (also used by hybrids).
  final int gasolinePrice;

  /// Pesos per litre of diesel.
  final int dieselPrice;

  /// Pesos per kWh.
  final int electricityPrice;
  final TollCategory tollCategory;

  /// Only stored for now: the planner will honor it.
  final bool avoidTolls;

  /// Pesos per litre, or per kWh for electric vehicles.
  int pesosFor(EnergySource energy) => switch (energy) {
    EnergySource.gasoline || EnergySource.hybrid => gasolinePrice,
    EnergySource.diesel => dieselPrice,
    EnergySource.electric => electricityPrice,
  };

  /// The default price for [energy].
  static int defaultPesosFor(EnergySource energy) => switch (energy) {
    EnergySource.gasoline || EnergySource.hybrid => defaultGasolinePrice,
    EnergySource.diesel => defaultDieselPrice,
    EnergySource.electric => defaultElectricityPrice,
  };

  /// The price of a litre (or kWh) of [energy].
  Money priceFor(EnergySource energy) =>
      Money.units(pesosFor(energy), currency, fractionDigits: 0);

  /// What [vehicle] spends in fuel or electricity over [distance].
  Money energyCost({required Kilometers distance, required Vehicle vehicle}) {
    final double units = vehicle.efficiency <= 0
        ? 0
        : distance.value / vehicle.efficiency;
    return Money.units(
      (units * pesosFor(vehicle.energy)).round(),
      currency,
      fractionDigits: 0,
    );
  }

  /// A copy with the price of [energy] set to [pesos]. Hybrids share the
  /// gasoline price.
  TravelPreferences withPrice(EnergySource energy, int pesos) =>
      switch (energy) {
        EnergySource.gasoline ||
        EnergySource.hybrid => copyWith(gasolinePrice: pesos),
        EnergySource.diesel => copyWith(dieselPrice: pesos),
        EnergySource.electric => copyWith(electricityPrice: pesos),
      };

  TravelPreferences copyWith({
    int? gasolinePrice,
    int? dieselPrice,
    int? electricityPrice,
    TollCategory? tollCategory,
    bool? avoidTolls,
  }) => TravelPreferences(
    gasolinePrice: gasolinePrice ?? this.gasolinePrice,
    dieselPrice: dieselPrice ?? this.dieselPrice,
    electricityPrice: electricityPrice ?? this.electricityPrice,
    tollCategory: tollCategory ?? this.tollCategory,
    avoidTolls: avoidTolls ?? this.avoidTolls,
  );

  @override
  List<Object?> get props => <Object?>[
    gasolinePrice,
    dieselPrice,
    electricityPrice,
    tollCategory,
    avoidTolls,
  ];
}
