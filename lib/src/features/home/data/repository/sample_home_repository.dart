import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/home/domain/entity/home_snapshot.dart';
import 'package:roadway/src/features/home/domain/repository/home_repository.dart';
import 'package:roadway/src/features/trip/domain/entity/trip.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// SAMPLE DATA. Stands in for the backend until trips and vehicles are stored:
/// the traveller, vehicle, trips, distances and costs below are illustrative,
/// and the route follows town centres, not real road geometry.
final class SampleHomeRepository implements HomeRepository {
  const SampleHomeRepository({this.withActiveTrip = true});

  /// False shows the planning state, with no trip in progress.
  final bool withActiveTrip;

  @override
  Future<HomeSnapshot> load() async {
    return HomeSnapshot(
      travellerName: 'Andrés',
      vehicle: _vehicle,
      activeTrip: withActiveTrip ? _coast : null,
      recentTrips: <Trip>[_boyaca, _guatape],
    );
  }

  static const Vehicle _vehicle = Vehicle(
    make: 'Toyota',
    model: 'RAV4',
    year: 2023,
    energy: EnergySource.gasoline,
    range: Kilometers(680),
    capacity: 55,
    efficiency: 12.4,
    paintArgb: 0xFF1F4FB8,
  );

  static final Trip _coast = Trip(
    id: 'sample-coast',
    origin: 'Medellín',
    destination: 'Cartagena',
    startsOn: DateTime(2026, 12, 18),
    endsOn: DateTime(2026, 12, 22),
    route: const <GeoPoint>[
      GeoPoint(6.2442, -75.5812),
      GeoPoint(6.3373, -75.5579),
      GeoPoint(6.4858, -75.3950),
      GeoPoint(6.6469, -75.4606),
      GeoPoint(6.9633, -75.4175),
      GeoPoint(7.1650, -75.4397),
      GeoPoint(7.5800, -75.4014),
      GeoPoint(7.9864, -75.1933),
      GeoPoint(8.4097, -75.5853),
      GeoPoint(8.9478, -75.4425),
      GeoPoint(9.3047, -75.3978),
      GeoPoint(9.7174, -75.1202),
      GeoPoint(10.3317, -75.4128),
      GeoPoint(10.3910, -75.4794),
    ],
    stops: const <TripStop>[
      TripStop(
        name: 'Yarumal',
        kind: StopKind.meal,
        at: Kilometers(122),
        position: GeoPoint(6.9633, -75.4175),
        note: 'Desayuno',
      ),
      TripStop(
        name: 'Caucasia',
        kind: StopKind.refuel,
        at: Kilometers(281),
        position: GeoPoint(7.9864, -75.1933),
        note: 'Llenar tanque',
      ),
      TripStop(
        name: 'Sincelejo',
        kind: StopKind.meal,
        at: Kilometers(472),
        position: GeoPoint(9.3047, -75.3978),
        note: 'Almuerzo · 45 min',
      ),
      TripStop(
        name: 'Cartagena',
        kind: StopKind.lodging,
        at: Kilometers(642),
        position: GeoPoint(10.3910, -75.4794),
        note: 'Hotel · check-in 19:00',
      ),
    ],
    length: const Kilometers(642),
    travelled: const Kilometers(214),
    estimatedCost: Money.units(318400, 'COP', fractionDigits: 0),
    fuelLevel: 0.24,
  );

  static final Trip _boyaca = Trip(
    id: 'sample-boyaca',
    origin: 'Bogotá',
    destination: 'Villa de Leyva',
    startsOn: DateTime(2026, 11, 7),
    endsOn: DateTime(2026, 11, 9),
    route: const <GeoPoint>[
      GeoPoint(4.7110, -74.0721),
      GeoPoint(5.0225, -73.9900),
      GeoPoint(5.3378, -73.8155),
      GeoPoint(5.5353, -73.3678),
      GeoPoint(5.6340, -73.5240),
    ],
    stops: const <TripStop>[],
    length: const Kilometers(176),
    travelled: const Kilometers(176),
    estimatedCost: Money.units(142000, 'COP', fractionDigits: 0),
  );

  static final Trip _guatape = Trip(
    id: 'sample-guatape',
    origin: 'Medellín',
    destination: 'Guatapé',
    startsOn: DateTime(2026, 10, 17),
    endsOn: DateTime(2026, 10, 18),
    route: const <GeoPoint>[
      GeoPoint(6.2442, -75.5812),
      GeoPoint(6.1530, -75.3740),
      GeoPoint(6.2200, -75.1900),
      GeoPoint(6.2337, -75.1584),
    ],
    stops: const <TripStop>[],
    length: const Kilometers(86),
    travelled: const Kilometers(86),
    estimatedCost: Money.units(64500, 'COP', fractionDigits: 0),
  );
}
