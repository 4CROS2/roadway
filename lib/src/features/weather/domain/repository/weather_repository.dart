import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_report.dart';

abstract interface class WeatherRepository {
  /// The weather at [point] now and over the next hours.
  ///
  /// Throws [WeatherUnavailable] when it cannot be had.
  Future<WeatherReport> at(GeoPoint point);
}

final class WeatherUnavailable implements Exception {
  const WeatherUnavailable(this.detail);

  final String detail;

  @override
  String toString() => 'WeatherUnavailable: $detail';
}
