import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/trip/domain/entity/trip.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_progress.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

const Vehicle car = Vehicle(
  make: 'Test',
  model: 'Car',
  year: 2024,
  energy: EnergySource.gasoline,
  range: Kilometers(400),
  capacity: 50,
  efficiency: 12,
  paintArgb: 0xFF000000,
);

Trip trip({double? fuelLevel = 0.5, double travelled = 100}) => Trip(
  id: 't',
  origin: 'A',
  destination: 'B',
  startsOn: DateTime(2026),
  endsOn: DateTime(2026, 1, 2),
  route: const <GeoPoint>[GeoPoint(0, 0), GeoPoint(0, 1), GeoPoint(0, 2)],
  stops: const <TripStop>[
    TripStop(
      name: 'Behind',
      kind: StopKind.meal,
      at: Kilometers(50),
      position: GeoPoint(0, 0.2),
    ),
    TripStop(
      name: 'Fuel',
      kind: StopKind.refuel,
      at: Kilometers(250),
      position: GeoPoint(0, 1),
    ),
    TripStop(
      name: 'End',
      kind: StopKind.lodging,
      at: Kilometers(400),
      position: GeoPoint(0, 2),
    ),
  ],
  length: const Kilometers(400),
  travelled: Kilometers(travelled),
  estimatedCost: Money.units(100, 'USD'),
  fuelLevel: fuelLevel,
);

void main() {
  test('reach adds the remaining tank to the distance travelled', () {
    final TripProgress progress = TripProgress.of(trip(), car);

    expect(progress.reach, const Kilometers(300));
  });

  test('forecasts only the stops ahead, with the range left on arrival', () {
    final TripProgress progress = TripProgress.of(trip(), car);

    expect(progress.upcoming.map((StopForecast f) => f.stop.name), <String>[
      'Fuel',
      'End',
    ]);
    expect(progress.upcoming.first.withinReach, isTrue);
    expect(progress.upcoming.first.rangeOnArrival, const Kilometers(50));
    expect(progress.upcoming.last.withinReach, isFalse);
    expect(progress.upcoming.last.rangeOnArrival, isNull);
  });

  test('knows no reach when the fuel level is unknown', () {
    final TripProgress progress = TripProgress.of(trip(fuelLevel: null), car);

    expect(progress.reach, isNull);
    expect(progress.upcoming.every((StopForecast f) => !f.withinReach), isTrue);
  });

  test('splits the route at the vehicle position', () {
    final TripProgress progress = TripProgress.of(trip(travelled: 200), car);

    expect(progress.position.longitude, closeTo(1, 1e-6));
    expect(progress.travelledRoute.first, const GeoPoint(0, 0));
    expect(progress.travelledRoute.last, progress.position);
    expect(progress.routeAhead.first, progress.position);
    expect(progress.routeAhead.last, const GeoPoint(0, 2));
  });
}
