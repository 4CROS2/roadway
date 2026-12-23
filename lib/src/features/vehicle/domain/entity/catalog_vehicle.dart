import 'package:equatable/equatable.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// Specifications the catalog knows for a make, model and year.
final class CatalogSpecs extends Equatable {
  const CatalogSpecs({this.energy, this.efficiency, this.vehicleClass});

  final EnergySource? energy;

  /// Combined consumption, km per litre (or per kWh), when published.
  final double? efficiency;
  final String? vehicleClass;

  @override
  List<Object?> get props => <Object?>[energy, efficiency, vehicleClass];
}
