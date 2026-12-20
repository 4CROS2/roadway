import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/geo_polyline.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/geo/polyline_codec.dart';
import 'package:roadway/src/features/home/data/repository/sample_routes.dart';

void main() {
  test('the sample route decodes to a 686 km drive from Medellín to Cartagena', () {
    final List<GeoPoint> route = decodePolyline(
      medellinCartagenaRoute.replaceAll('\n', ''),
    );
    final GeoPolyline line = GeoPolyline(route);

    expect(route.first.latitude, closeTo(6.24, 0.05));
    expect(route.last.latitude, closeTo(10.39, 0.05));
    expect(line.length, closeTo(686, 15));
  });

  test('decodes a known polyline6', () {
    // Encoding of (38.5, -120.2), (40.7, -120.95) at precision 6.
    final List<GeoPoint> points = decodePolyline(
      '_izlhA~rlgdF_{geC~ywl@',
    );
    expect(points.first.latitude, closeTo(38.5, 1e-6));
    expect(points.last.longitude, closeTo(-120.95, 1e-6));
  });
}
