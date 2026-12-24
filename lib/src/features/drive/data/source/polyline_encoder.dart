import 'package:roadway/src/core/geo/map_viewport.dart';

/// Encodes [points] with Google's algorithm and six decimal places, the
/// inverse of `decodePolyline`.
String encodePolyline(List<GeoPoint> points) {
  final StringBuffer encoded = StringBuffer();

  void write(int delta) {
    int value = delta < 0 ? ~(delta << 1) : delta << 1;
    while (value >= 0x20) {
      encoded.writeCharCode((0x20 | (value & 0x1f)) + 63);
      value >>= 5;
    }
    encoded.writeCharCode(value + 63);
  }

  int latitude = 0;
  int longitude = 0;
  for (final GeoPoint point in points) {
    // Rounded before subtracting, so errors do not add up along the line.
    final int nextLatitude = (point.latitude * 1e6).round();
    final int nextLongitude = (point.longitude * 1e6).round();
    write(nextLatitude - latitude);
    write(nextLongitude - longitude);
    latitude = nextLatitude;
    longitude = nextLongitude;
  }
  return encoded.toString();
}
