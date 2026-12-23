import 'package:equatable/equatable.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';

/// The weather expected at one hour.
final class HourlyForecast extends Equatable {
  const HourlyForecast({
    required this.time,
    required this.condition,
    required this.description,
    this.temperature,
    this.precipitationChance,
    this.isDay,
  });

  final DateTime time;
  final SkyCondition condition;
  final String description;

  /// °C.
  final double? temperature;

  /// 0..100.
  final int? precipitationChance;
  final bool? isDay;

  @override
  List<Object?> get props => <Object?>[
    time,
    condition,
    description,
    temperature,
    precipitationChance,
    isDay,
  ];
}

/// Something about the weather worth driving differently for.
final class WeatherAlert extends Equatable {
  const WeatherAlert({
    required this.message,
    required this.from,
    this.warning = false,
  });

  /// Spanish, ready to show.
  final String message;
  final DateTime from;

  /// A warning rather than an advisory.
  final bool warning;

  @override
  List<Object?> get props => <Object?>[message, from, warning];
}

/// The weather at a place: now, the next hours and what to watch for.
final class WeatherReport extends Equatable {
  const WeatherReport({
    required this.current,
    this.hourly = const <HourlyForecast>[],
    this.alerts = const <WeatherAlert>[],
  });

  final WeatherNow current;

  /// The coming hours, in order (about half a day).
  final List<HourlyForecast> hourly;

  /// Worst first.
  final List<WeatherAlert> alerts;

  /// The forecast hour closest to [time], when the report reaches it.
  HourlyForecast? at(DateTime time) {
    HourlyForecast? best;
    Duration? gap;
    for (final HourlyForecast hour in hourly) {
      final Duration distance = hour.time.difference(time).abs();
      if (gap == null || distance < gap) {
        best = hour;
        gap = distance;
      }
    }
    return gap != null && gap <= const Duration(minutes: 45) ? best : null;
  }

  @override
  List<Object?> get props => <Object?>[current, hourly, alerts];
}
