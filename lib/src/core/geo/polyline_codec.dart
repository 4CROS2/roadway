import 'package:roadway/src/core/geo/map_viewport.dart';

/// Decodes an encoded polyline (Google's algorithm) with [precision] decimal
/// places: 5 for most services, 6 for Mapbox `polyline6`.
List<GeoPoint> decodePolyline(String encoded, {int precision = 6}) {
  final double factor = precision == 6 ? 1e6 : 1e5;
  final List<GeoPoint> points = <GeoPoint>[];
  int index = 0;
  int latitude = 0;
  int longitude = 0;

  int next() {
    int result = 0;
    int shift = 0;
    int byte;
    do {
      byte = encoded.codeUnitAt(index++) - 63;
      result |= (byte & 0x1f) << shift;
      shift += 5;
    } while (byte >= 0x20);
    return (result & 1) != 0 ? ~(result >> 1) : result >> 1;
  }

  while (index < encoded.length) {
    latitude += next();
    longitude += next();
    points.add(GeoPoint(latitude / factor, longitude / factor));
  }
  return points;
}
