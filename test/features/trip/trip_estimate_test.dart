import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_estimate.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

void main() {
  const Vehicle car = Vehicle(
    make: 'Toyota',
    model: 'Corolla Cross',
    year: 2027,
    energy: EnergySource.gasoline,
    range: Kilometers(650),
    capacity: 47,
    efficiency: 13.8,
    paintArgb: 0xFF24477F,
  );
  final Money price = Money.units(4230, 'COP', fractionDigits: 0);

  test('prices the litres the car burns on the way', () {
    final TripEstimate estimate = TripEstimate.of(
      distance: const Kilometers(276),
      vehicle: car,
      pricePerUnit: price,
    );
    expect(estimate.energy, closeTo(20, 1e-9));
    expect(estimate.cost, Money.units(84600, 'COP', fractionDigits: 0));
    expect(estimate.energyStops, 0);
  });

  test('counts a refuel each time the range runs out', () {
    TripEstimate stopsFor(double km) => TripEstimate.of(
      distance: Kilometers(km),
      vehicle: car,
      pricePerUnit: price,
    );
    expect(stopsFor(650).energyStops, 0);
    expect(stopsFor(873).energyStops, 1);
    expect(stopsFor(1400).energyStops, 2);
  });
}
