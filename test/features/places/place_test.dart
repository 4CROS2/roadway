import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';
import 'package:roadway/src/features/places/domain/entity/place_links.dart';
import 'package:roadway/src/features/places/presentation/widgets/place_category_style.dart';

const Place _place = Place(
  id: 'a',
  name: 'Hotel Balcón de Ayacucho',
  category: PlaceCategory.lodging,
  point: GeoPoint(6.2473063, -75.56516145),
  address: 'Av. Ayacucho #3534',
  locality: 'Medellín, 050012, Colombia',
  phone: '+57 (4) 321-8033',
  website: 'www.example.com/hotel',
);

void main() {
  test('categories match the API names', () {
    expect(PlaceCategory.fromApi('lodging'), PlaceCategory.lodging);
    expect(PlaceCategory.fromApi('fuel'), PlaceCategory.fuel);
    expect(PlaceCategory.fromApi('charging'), PlaceCategory.charging);
    expect(PlaceCategory.fromApi('hotel'), isNull);
  });

  test('opening hours read as today', () {
    // 23 Dec 2026 is a Wednesday (day 3 counting from Sunday).
    final DateTime wednesday = DateTime(2026, 12, 23, 10);
    expect(
      const OpenHours(alwaysOpen: true).summary(wednesday),
      'Abierto 24 horas',
    );
    const OpenHours office = OpenHours(
      periods: <OpenPeriod>[
        OpenPeriod(day: 3, open: '08:00', close: '17:00'),
        OpenPeriod(day: 4, open: '08:00', close: '17:00'),
      ],
    );
    expect(office.summary(wednesday), 'Hoy: 08:00–17:00');
    expect(office.summary(DateTime(2026, 12, 27)), 'Hoy: cerrado');
    expect(const OpenHours().summary(wednesday), isNull);
  });

  test('links call, open the website and give directions', () {
    expect(PlaceLinks.call(_place).toString(), 'tel:+5743218033');
    expect(
      PlaceLinks.website(_place).toString(),
      'https://www.example.com/hotel',
    );
    expect(
      PlaceLinks.website(
        const Place(
          id: 'b',
          name: 'x',
          category: PlaceCategory.fuel,
          point: GeoPoint(0, 0),
          website: 'javascript:alert(1)',
        ),
      ),
      isNull,
    );

    final Uri google = PlaceLinks.directions(_place, apple: false);
    expect(google.host, 'www.google.com');
    expect(google.queryParameters['destination'], '6.247306,-75.565161');
    final Uri apple = PlaceLinks.directions(_place, apple: true);
    expect(apple.host, 'maps.apple.com');
    expect(apple.queryParameters['daddr'], '6.247306,-75.565161');
  });

  test('distances read naturally', () {
    expect(distanceLabel(78), '80 m');
    expect(distanceLabel(2380), '2,4 km');
    expect(distanceLabel(18200), '18 km');
    expect(radiusLabel(25000), '25 km');
  });

  test('distanceBetween is about right', () {
    final double d = distanceBetween(
      const GeoPoint(6.2476, -75.5658),
      const GeoPoint(6.2746, -75.5658),
    );
    expect(d, closeTo(3002, 10));
  });
}
