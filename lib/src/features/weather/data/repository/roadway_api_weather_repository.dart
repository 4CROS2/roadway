import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_report.dart';
import 'package:roadway/src/features/weather/domain/repository/weather_repository.dart';

/// Live weather from the Roadway API (`GET /api/weather`), which needs an
/// Appwrite JWT. The API caches per ~1 km and says when to ask again.
final class RoadwayApiWeatherRepository implements WeatherRepository {
  RoadwayApiWeatherRepository({
    required this.baseUrl,
    required this.token,
    HttpClient? client,
  }) : _client = client ?? HttpClient();

  final String baseUrl;

  /// Returns a fresh Appwrite JWT.
  final Future<String> Function() token;
  final HttpClient _client;

  @override
  Future<WeatherReport> at(GeoPoint point) async {
    if (baseUrl.isEmpty) {
      throw const WeatherUnavailable('ROADWAY_API_URL is not configured');
    }
    final Uri uri = Uri.parse(baseUrl).replace(
      path: '/api/weather',
      queryParameters: <String, String>{
        'lat': point.latitude.toStringAsFixed(4),
        'lon': point.longitude.toStringAsFixed(4),
      },
    );
    final String body;
    try {
      final HttpClientRequest request = await _client
          .getUrl(uri)
          .timeout(const Duration(seconds: 10));
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${await token().timeout(const Duration(seconds: 10))}',
      );
      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw WeatherUnavailable('${response.statusCode}');
      }
    } on WeatherUnavailable {
      rethrow;
    } on SocketException catch (error) {
      throw WeatherUnavailable(error.message);
    } on TimeoutException {
      throw const WeatherUnavailable('timeout');
    } on Exception catch (error) {
      // No session token, TLS or HTTP failures: the forecast is just
      // unavailable, never a stuck spinner.
      throw WeatherUnavailable('$error');
    }
    try {
      return parse(jsonDecode(body));
    } on Object catch (error) {
      throw WeatherUnavailable('unexpected response: $error');
    }
  }

  /// Reads the `{"data": report}` envelope of `/api/weather`.
  static WeatherReport parse(Object? json) {
    final Map<String, Object?> data =
        (json! as Map<String, Object?>)['data']! as Map<String, Object?>;
    final Map<String, Object?> point = data['point']! as Map<String, Object?>;
    final Map<String, Object?> current =
        data['current']! as Map<String, Object?>;
    double? number(String key) => (current[key] as num?)?.toDouble();
    final WeatherNow now = WeatherNow(
      point: GeoPoint(
        (point['lat']! as num).toDouble(),
        (point['lon']! as num).toDouble(),
      ),
      condition: SkyCondition.fromKey(current['condition'] as String? ?? ''),
      description: current['description'] as String? ?? '',
      temperature: number('temperature_c'),
      feelsLike: number('feels_like_c'),
      precipitation: number('precipitation_mm_h') ?? 0,
      windSpeed: number('wind_kmh') ?? 0,
      isDay: current['is_day'] as bool?,
      observedAt: DateTime.parse(current['time']! as String),
      nextUpdateAt: DateTime.parse(data['next_update_at']! as String),
    );
    return WeatherReport(
      current: now,
      hourly: <HourlyForecast>[
        for (final Object? item in data['hourly'] as List<Object?>? ?? const [])
          if (item case final Map<String, Object?> hour)
            HourlyForecast(
              time: DateTime.parse(hour['time']! as String),
              condition: SkyCondition.fromKey(
                hour['condition'] as String? ?? '',
              ),
              description: hour['description'] as String? ?? '',
              temperature: (hour['temperature_c'] as num?)?.toDouble(),
              precipitationChance: (hour['precipitation_chance'] as num?)
                  ?.round(),
              isDay: hour['is_day'] as bool?,
            ),
      ],
      alerts: <WeatherAlert>[
        for (final Object? item in data['alerts'] as List<Object?>? ?? const [])
          if (item case final Map<String, Object?> alert)
            WeatherAlert(
              message: alert['message'] as String? ?? '',
              from: DateTime.parse(alert['from']! as String),
              warning: alert['severity'] == 'warning',
            ),
      ],
    );
  }
}
