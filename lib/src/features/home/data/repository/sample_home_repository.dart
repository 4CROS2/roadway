import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/geo_polyline.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/geo/polyline_codec.dart';
import 'package:roadway/src/features/home/data/repository/sample_routes.dart';
import 'package:roadway/src/features/home/domain/entity/home_snapshot.dart';
import 'package:roadway/src/features/home/domain/repository/home_repository.dart';
import 'package:roadway/src/features/trip/domain/entity/trip.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';

/// SAMPLE DATA. Stands in for the backend until trips and vehicles are stored:
/// the traveller, vehicle, trips, distances and costs below are illustrative.
/// The active trip follows a real driving route; recent trips join town
/// centres.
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
    model: 'Corolla Cross',
    year: 2027,
    energy: EnergySource.gasoline,
    range: Kilometers(650),
    capacity: 47,
    efficiency: 13.8,
    paintArgb: 0xFF24477F,
  );

  static final Trip _coast = _onRoute(
    route: decodePolyline(medellinCartagenaRoute.replaceAll('\n', '')),
    travelled: 230,
    stops: const <(String, StopKind, GeoPoint, String)>[
      ('Yarumal', StopKind.meal, GeoPoint(6.9633, -75.4175), 'Desayuno'),
      (
        'Caucasia',
        StopKind.refuel,
        GeoPoint(7.9864, -75.1933),
        'Llenar tanque',
      ),
      (
        'Sincelejo',
        StopKind.meal,
        GeoPoint(9.3047, -75.3978),
        'Almuerzo · 45 min',
      ),
      (
        'Cartagena',
        StopKind.lodging,
        GeoPoint(10.3910, -75.4794),
        'Hotel · check-in 19:00',
      ),
    ],
  );

  /// Builds the active trip with each stop placed by its distance along the
  /// real route.
  static Trip _onRoute({
    required List<GeoPoint> route,
    required double travelled,
    required List<(String, StopKind, GeoPoint, String)> stops,
  }) {
    final GeoPolyline line = GeoPolyline(route);
    return Trip(
      id: 'sample-coast',
      origin: 'Medellín',
      destination: 'Cartagena',
      startsOn: DateTime(2026, 12, 18),
      endsOn: DateTime(2026, 12, 22),
      route: route,
      stops: <TripStop>[
        for (final (String name, StopKind kind, GeoPoint at, String note)
            in stops)
          TripStop(
            name: name,
            kind: kind,
            at: Kilometers(line.distanceAlong(at).roundToDouble()),
            position: at,
            note: note,
          ),
      ],
      length: Kilometers(line.length.roundToDouble()),
      travelled: Kilometers(travelled),
      estimatedCost: Money.units(318400, 'COP', fractionDigits: 0),
      fuelLevel: 0.26,
    );
  }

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
