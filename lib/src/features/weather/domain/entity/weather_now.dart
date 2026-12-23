import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';

/// The sky as the Roadway API names it (`condition` in `/api/weather`).
enum SkyCondition {
  clear,
  mostlyClear,
  partlyCloudy,
  overcast,
  fog,
  drizzle,
  rain,
  heavyRain,
  freezingRain,
  snow,
  heavySnow,
  thunderstorm,
  unknown;

  static SkyCondition fromKey(String key) => switch (key) {
    'clear' => clear,
    'mostly_clear' => mostlyClear,
    'partly_cloudy' => partlyCloudy,
    'overcast' => overcast,
    'fog' => fog,
    'drizzle' => drizzle,
    'rain' || 'showers' => rain,
    'heavy_rain' => heavyRain,
    'freezing_drizzle' || 'freezing_rain' => freezingRain,
    'snow' => snow,
    'heavy_snow' => heavySnow,
    'thunderstorm' => thunderstorm,
    _ => unknown,
  };
}

/// The weather where the traveller is, as last reported by the API.
final class WeatherNow extends Equatable {
  const WeatherNow({
    required this.point,
    required this.condition,
    required this.description,
    required this.observedAt,
    required this.nextUpdateAt,
    this.temperature,
    this.feelsLike,
    this.precipitation = 0,
    this.windSpeed = 0,
    this.isDay,
  });

  /// The point the report is for (rounded by the API to about 1 km).
  final GeoPoint point;
  final SkyCondition condition;

  /// Spanish description, ready to show ("Parcialmente nublado").
  final String description;

  /// °C.
  final double? temperature;
  final double? feelsLike;

  /// mm/h.
  final double precipitation;

  /// km/h.
  final double windSpeed;
  final bool? isDay;
  final DateTime observedAt;

  /// When the API expects newer data; asking earlier returns the same report.
  final DateTime nextUpdateAt;

  @override
  List<Object?> get props => <Object?>[
    point,
    condition,
    description,
    temperature,
    feelsLike,
    precipitation,
    windSpeed,
    isDay,
    observedAt,
    nextUpdateAt,
  ];
}
