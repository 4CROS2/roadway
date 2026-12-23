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

  /// What the sky is doing; at night under a clear sky, also the moon.
  String? get summary {
    final WeatherNow? weather = this.weather;
    if (weather == null || weather.description.isEmpty) return null;
    if (scene.starVisibility > 0.4) {
      return '${weather.description} · ${scene.moonPhase.label}';
    }
    return weather.description;
  }

  @override
  List<Object?> get props => <Object?>[scene, weather];
}
