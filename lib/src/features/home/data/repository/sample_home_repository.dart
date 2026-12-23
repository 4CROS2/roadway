import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/geo/geo_polyline.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/geo/polyline_codec.dart';
import 'package:roadway/src/features/destination/domain/entity/destination.dart';
import 'package:roadway/src/features/home/data/repository/sample_photos.dart';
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
      home: 'Medellín',
      inspiration: _inspiration,
      // About COP 16.000 per gallon of regular gasoline.
      energyPrice: Money.units(4230, 'COP', fractionDigits: 0),
    );
  }

  /// Nissan Qashqai 1.3 DIG-T mild hybrid: 55 L tank, about 6,4 L/100 km.
  static const Vehicle _vehicle = Vehicle(
    make: 'Nissan',
    model: 'Qashqai',
    year: 2022,
    energy: EnergySource.gasoline,
    range: Kilometers(860),
    capacity: 55,
    efficiency: 15.6,
    paintArgb: 0xFF1D3F8F,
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
      cover: SamplePhotos.cartagena,
    );
  }

  static final Trip _boyaca = Trip(
    id: 'sample-boyaca',
    cover: SamplePhotos.villaDeLeyva,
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
    cover: SamplePhotos.guatape,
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

  /// Road distances and times from Medellín, rounded.
  static const List<Destination> _inspiration = <Destination>[
    Destination(
      id: 'salento',
      name: 'Salento',
      region: 'Quindío',
      position: GeoPoint(4.6370, -75.5700),
      photo: SamplePhotos.salento,
      gallery: SamplePhotos.salentoGallery,
      distance: Kilometers(262),
      drive: Duration(hours: 5, minutes: 30),
      summary: 'Pueblo cafetero a la entrada del valle de Cocora y sus palmas de cera.',
    ),
    Destination(
      id: 'guatape',
      name: 'Guatapé',
      region: 'Antioquia',
      position: GeoPoint(6.2330, -75.1580),
      photo: SamplePhotos.guatape,
      gallery: SamplePhotos.guatapeGallery,
      distance: Kilometers(79),
      drive: Duration(hours: 1, minutes: 50),
      summary: 'El embalse de El Peñol, zócalos de colores y la Piedra.',
    ),
    Destination(
      id: 'tayrona',
      name: 'Parque Tayrona',
      region: 'Magdalena',
      position: GeoPoint(11.3060, -74.0280),
      photo: SamplePhotos.tayrona,
      gallery: SamplePhotos.tayronaGallery,
      distance: Kilometers(873),
      drive: Duration(hours: 14, minutes: 40),
      summary:
          'Playas entre la sierra y el mar Caribe, al oriente de Santa Marta.',
    ),
    Destination(
      id: 'villa-de-leyva',
      name: 'Villa de Leyva',
      region: 'Boyacá',
      position: GeoPoint(5.6330, -73.5250),
      photo: SamplePhotos.villaDeLeyva,
      gallery: SamplePhotos.villaDeLeyvaGallery,
      distance: Kilometers(468),
      drive: Duration(hours: 9, minutes: 10),
      summary: 'Plaza empedrada, casas coloniales blancas y desierto de la Candelaria.',
    ),
  ];
}
