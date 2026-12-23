import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// What a drive costs in a given vehicle: energy used, its price, and how many
/// times the vehicle has to refuel or recharge on the way.
final class TripEstimate extends Equatable {
  const TripEstimate({
    required this.distance,
    required this.energy,
    required this.cost,
    required this.energyStops,
  });

  /// Estimates a one-way drive of [distance] in [vehicle], leaving with a full
  /// tank, at [pricePerUnit] per litre (or kWh).
  factory TripEstimate.of({
    required Kilometers distance,
    required Vehicle vehicle,
    required Money pricePerUnit,
  }) {
    final double energy = distance.value / vehicle.efficiency;
    final int stops = vehicle.range.value <= 0
        ? 0
        : (distance.value / vehicle.range.value).ceil() - 1;
    return TripEstimate(
      distance: distance,
      energy: energy,
      cost: Money(
        (pricePerUnit.minorUnits * energy).round(),
        pricePerUnit.currency,
        fractionDigits: pricePerUnit.fractionDigits,
      ),
      energyStops: stops < 0 ? 0 : stops,
    );
  }

  final Kilometers distance;

  /// Litres, or kWh for electric vehicles.
  final double energy;
  final Money cost;
  final int energyStops;

  @override
  List<Object?> get props => <Object?>[distance, energy, cost, energyStops];
}
