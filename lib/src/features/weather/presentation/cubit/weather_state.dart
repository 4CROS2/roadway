part of 'weather_cubit.dart';

final class WeatherState extends Equatable {
  const WeatherState({required this.scene, this.weather});

  final SkyScene scene;

  /// The latest report, null until the first one arrives.
  final WeatherNow? weather;

  WeatherState copyWith({SkyScene? scene, WeatherNow? weather}) => WeatherState(
    scene: scene ?? this.scene,
    weather: weather ?? this.weather,
  );

  /// Rounded temperature ("24°"), when known.
  String? get temperature => switch (weather?.temperature) {
    final double value => '${value.round()}°',
    null => null,
  };

  /// What the sky is doing; at night, also the moon, but only when it can be
  /// seen (never through overcast, rain, snow or fog).
  String? get summary {
    final WeatherNow? weather = this.weather;
    if (weather == null || weather.description.isEmpty) return null;
    if (scene.daylight < 0.4 && scene.orbVisibility > 0.5) {
      return '${weather.description} · ${scene.moonPhase.label}';
    }
    return weather.description;
  }

  @override
  List<Object?> get props => <Object?>[scene, weather];
}
