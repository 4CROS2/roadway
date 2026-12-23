import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/destination/presentation/cubit/destination_weather_cubit.dart';
import 'package:roadway/src/features/destination/presentation/cubit/photo_index_cubit.dart';
import 'package:roadway/src/features/weather/data/repository/roadway_api_weather_repository.dart';
import 'package:roadway/src/features/weather/domain/entity/sky_scene.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_report.dart';
import 'package:roadway/src/features/weather/domain/repository/weather_repository.dart';

const GeoPoint _guatape = GeoPoint(6.233, -75.158);

Map<String, Object?> _json({List<Object?> hourly = const <Object?>[]}) =>
    <String, Object?>{
      'data': <String, Object?>{
        'point': <String, Object?>{'lat': 6.23, 'lon': -75.16},
        'timezone': 'America/Bogota',
        'current': <String, Object?>{
          'time': '2026-12-23T15:00:00Z',
          'temperature_c': 21.6,
          'feels_like_c': 22.1,
          'precipitation_mm_h': 0.2,
          'code': 2,
          'condition': 'partly_cloudy',
          'description': 'Parcialmente nublado',
          'wind_kmh': 9.4,
          'wind_gusts_kmh': 20,
          'is_day': true,
        },
        'nowcast': <Object?>[],
        'hourly': hourly,
        'alerts': <Object?>[
          <String, Object?>{
            'kind': 'rain_soon',
            'severity': 'advisory',
            'from': '2026-12-23T15:30:00Z',
            'message': 'Lluvia en los próximos 30 minutos',
          },
        ],
        'next_update_at': '2026-12-23T15:15:00Z',
      },
    };

Map<String, Object?> _hour(String time, String condition, double temp) =>
    <String, Object?>{
      'time': time,
      'temperature_c': temp,
      'precipitation_mm_h': 0,
      'precipitation_chance': 40,
      'code': 61,
      'condition': condition,
      'description': 'Lluvia ligera',
      'wind_kmh': 5,
      'wind_gusts_kmh': 10,
      'is_day': true,
    };

class _FakeWeather implements WeatherRepository {
  WeatherReport? report;
  int calls = 0;

  @override
  Future<WeatherReport> at(GeoPoint point) async {
    calls++;
    return report ?? (throw const WeatherUnavailable('offline'));
  }
}

void main() {
  group('RoadwayApiWeatherRepository.parse', () {
    test('reads now, the hours and the alerts', () {
      final WeatherReport report = RoadwayApiWeatherRepository.parse(
        _json(
          hourly: <Object?>[_hour('2026-12-23T16:00:00Z', 'showers', 20.4)],
        ),
      );
      expect(report.current.condition, SkyCondition.partlyCloudy);
      expect(report.current.temperature, 21.6);
      expect(report.current.isDay, isTrue);
      expect(report.current.nextUpdateAt, DateTime.utc(2026, 12, 23, 15, 15));
      expect(report.hourly.single.condition, SkyCondition.rain);
      expect(report.hourly.single.precipitationChance, 40);
      expect(report.alerts.single.warning, isFalse);
    });
  });

  group('WeatherReport.at', () {
    final WeatherReport report = RoadwayApiWeatherRepository.parse(
      _json(
        hourly: <Object?>[
          _hour('2026-12-23T16:00:00Z', 'rain', 20),
          _hour('2026-12-23T17:00:00Z', 'rain', 19),
        ],
      ),
    );

    test('picks the closest hour', () {
      expect(report.at(DateTime.utc(2026, 12, 23, 16, 40))!.temperature, 19);
    });

    test('is null past the end of the forecast', () {
      expect(report.at(DateTime.utc(2026, 12, 24, 3)), isNull);
    });
  });

  group('SkyScene', () {
    test('names the moon phases', () {
      // Full moon on 2026-12-24 01:28 UTC; new moon on 2026-12-09 00:52 UTC.
      expect(
        SkyScene.at(now: DateTime.utc(2026, 12, 24, 1)).moonPhase,
        MoonPhase.fullMoon,
      );
      expect(
        SkyScene.at(now: DateTime.utc(2026, 12, 9, 1)).moonPhase,
        MoonPhase.newMoon,
      );
    });

    test('the sun is up at noon in Medellín and down at midnight', () {
      // Local noon there is about 17:00 UTC.
      expect(
        SkyScene.sunElevation(DateTime.utc(2026, 12, 23, 17), _guatape),
        greaterThan(55),
      );
      expect(
        SkyScene.sunElevation(DateTime.utc(2026, 12, 24, 5), _guatape),
        lessThan(-50),
      );
    });

    test('a storm brings clouds, rain and lightning', () {
      final WeatherNow storm = WeatherNow(
        point: _guatape,
        condition: SkyCondition.thunderstorm,
        description: 'Tormenta',
        temperature: 18,
        observedAt: DateTime.utc(2026, 12, 23, 17),
        nextUpdateAt: DateTime.utc(2026, 12, 23, 17, 15),
      );
      final SkyScene scene = SkyScene.at(
        now: DateTime.utc(2026, 12, 23, 17),
        weather: storm,
      );
      expect(scene.cloudCover, 1);
      expect(scene.storm, 1);
      expect(scene.rain, greaterThan(0.5));
      expect(scene.daylight, 1);
      expect(scene.starVisibility, 0);
    });

    test('cold grows below 12 °C', () {
      SkyScene at(double temperature) => SkyScene.at(
        now: DateTime.utc(2026, 12, 23, 17),
        weather: WeatherNow(
          point: _guatape,
          condition: SkyCondition.clear,
          description: 'Despejado',
          temperature: temperature,
          observedAt: DateTime.utc(2026, 12, 23, 17),
          nextUpdateAt: DateTime.utc(2026, 12, 23, 17, 15),
        ),
      );
      expect(at(20).cold, 0);
      expect(at(6).cold, closeTo(0.5, 0.01));
      expect(at(-3).cold, 1);
    });
  });

  group('DestinationWeatherCubit', () {
    final DateTime now = DateTime.utc(2026, 12, 23, 15);

    test('loads the forecast and the weather on arrival', () async {
      final _FakeWeather weather = _FakeWeather()
        ..report = RoadwayApiWeatherRepository.parse(
          _json(hourly: <Object?>[_hour('2026-12-23T17:00:00Z', 'rain', 19)]),
        );
      final DestinationWeatherCubit cubit = DestinationWeatherCubit(
        repository: weather,
        position: _guatape,
        drive: const Duration(hours: 1, minutes: 50),
        clock: () => now,
      );
      await cubit.load();
      expect(cubit.state.status, DestinationWeatherStatus.ready);
      expect(cubit.state.arrival, DateTime.utc(2026, 12, 23, 16, 50));
      expect(cubit.state.atArrival?.temperature, 19);
      await cubit.close();
    });

    test('says unavailable when there is nothing to show', () async {
      final DestinationWeatherCubit cubit = DestinationWeatherCubit(
        repository: _FakeWeather(),
        position: _guatape,
        drive: const Duration(hours: 2),
        clock: () => now,
      );
      await cubit.load();
      expect(cubit.state.status, DestinationWeatherStatus.unavailable);
      await cubit.close();
    });

    test('keeps the last forecast when a refresh fails', () async {
      final _FakeWeather weather = _FakeWeather()
        ..report = RoadwayApiWeatherRepository.parse(_json());
      final DestinationWeatherCubit cubit = DestinationWeatherCubit(
        repository: weather,
        position: _guatape,
        drive: const Duration(hours: 2),
        clock: () => now,
      );
      await cubit.load();
      weather.report = null;
      await cubit.load();
      expect(cubit.state.status, DestinationWeatherStatus.ready);
      expect(cubit.state.report, isNotNull);
      await cubit.close();
    });
  });

  test('PhotoIndexCubit stays within the gallery', () {
    final PhotoIndexCubit cubit = PhotoIndexCubit(count: 3)..show(7);
    expect(cubit.state, 2);
    cubit.show(-1);
    expect(cubit.state, 0);
  });
}
