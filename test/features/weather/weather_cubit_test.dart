import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/weather/domain/entity/sky_scene.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_report.dart';
import 'package:roadway/src/features/weather/domain/repository/weather_repository.dart';
import 'package:roadway/src/features/weather/presentation/cubit/weather_cubit.dart';

const GeoPoint _medellin = GeoPoint(6.2442, -75.5812);

/// About 1 km north of [_medellin].
const GeoPoint _nearby = GeoPoint(6.2532, -75.5812);

/// About 11 km north of [_medellin].
const GeoPoint _farther = GeoPoint(6.3442, -75.5812);

final DateTime _now = DateTime.utc(2026, 12, 23, 17);

class _FakeWeather implements WeatherRepository {
  final List<GeoPoint> asked = <GeoPoint>[];

  @override
  Future<WeatherReport> at(GeoPoint point) async {
    asked.add(point);
    return WeatherReport(
      current: WeatherNow(
        point: point,
        condition: SkyCondition.rain,
        description: 'Lluvia',
        temperature: 18.4,
        observedAt: _now,
        nextUpdateAt: _now.add(const Duration(minutes: 15)),
      ),
    );
  }
}

void main() {
  late _FakeWeather repository;
  late StreamController<GeoPoint> positions;
  late WeatherCubit cubit;

  setUp(() {
    repository = _FakeWeather();
    positions = StreamController<GeoPoint>();
    cubit = WeatherCubit(
      repository: repository,
      positions: positions.stream,
      clock: () => _now,
    );
  });

  tearDown(() async {
    await cubit.close();
    await positions.close();
  });

  test('asks for the weather at the first position', () async {
    positions.add(_medellin);
    await pumpEventQueue();
    expect(repository.asked, <GeoPoint>[_medellin]);
    expect(cubit.state.weather?.condition, SkyCondition.rain);
    expect(cubit.state.temperature, '18°');
    expect(cubit.state.scene.rain, greaterThan(0));
  });

  test('does not ask again within 3 km, does after moving away', () async {
    positions.add(_medellin);
    await pumpEventQueue();
    positions.add(_nearby);
    await pumpEventQueue();
    expect(repository.asked, hasLength(1));

    positions.add(_farther);
    await pumpEventQueue();
    expect(repository.asked, <GeoPoint>[_medellin, _farther]);
  });

  test('stops listening to positions when closed', () async {
    await cubit.close();
    expect(positions.hasListener, isFalse);
  });

  test('a clear night names the moon; overcast days take dark text', () {
    const SkyScene night = SkyScene(
      daylight: 0,
      cloudCover: 0.05,
      moonAge: 0.5,
    );
    expect(night.darkSky, isTrue);
    expect(night.moonPhase, MoonPhase.fullMoon);
    const SkyScene grey = SkyScene(daylight: 1, cloudCover: 0.9, moonAge: 0);
    expect(grey.darkSky, isFalse);
  });

  group('what can be seen through the sky', () {
    // Midnight in Medellín.
    final DateTime midnight = DateTime.utc(2026, 12, 23, 5);
    WeatherNow at(SkyCondition condition, String description) => WeatherNow(
      point: _medellin,
      condition: condition,
      description: description,
      temperature: 16,
      observedAt: midnight,
      nextUpdateAt: midnight,
    );
    SkyScene night(SkyCondition condition) =>
        SkyScene.at(now: midnight, weather: at(condition, ''));

    test('a drizzly night hides the moon and the stars', () {
      final SkyScene scene = night(SkyCondition.drizzle);
      expect(scene.orbVisibility, closeTo(0, 0.001));
      expect(scene.starVisibility, 0);
      final WeatherState state = WeatherState(
        scene: scene,
        weather: at(SkyCondition.drizzle, 'Llovizna ligera'),
      );
      expect(state.summary, 'Llovizna ligera');
    });

    test('a clear night shows them, and names the moon', () {
      final SkyScene scene = night(SkyCondition.clear);
      expect(scene.orbVisibility, closeTo(1, 0.001));
      expect(scene.starVisibility, greaterThan(0.95));
      final WeatherState state = WeatherState(
        scene: scene,
        weather: at(SkyCondition.clear, 'Despejado'),
      );
      expect(state.summary, startsWith('Despejado · '));
    });

    test('partly cloudy lets some through', () {
      final double visible = night(SkyCondition.partlyCloudy).orbVisibility;
      expect(visible, greaterThan(0.2));
      expect(visible, lessThan(0.9));
    });

    test('overcast, rain, snow, storms and fog hide them', () {
      for (final SkyCondition condition in <SkyCondition>[
        SkyCondition.overcast,
        SkyCondition.rain,
        SkyCondition.heavyRain,
        SkyCondition.snow,
        SkyCondition.thunderstorm,
        SkyCondition.fog,
      ]) {
        expect(night(condition).orbVisibility, 0, reason: condition.name);
        expect(night(condition).starVisibility, 0, reason: condition.name);
      }
    });

    test('there are no stars by day', () {
      final SkyScene noon = SkyScene.at(
        now: DateTime.utc(2026, 12, 23, 17),
        weather: at(SkyCondition.clear, ''),
      );
      expect(noon.orbVisibility, closeTo(1, 0.001));
      expect(noon.starVisibility, closeTo(0, 0.001));
    });
  });
}
