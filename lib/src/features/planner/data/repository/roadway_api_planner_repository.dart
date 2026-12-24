import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/geo/polyline_codec.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';

typedef _Json = Map<String, Object?>;

/// Place search (`GET /api/geocoding/search`), trip planning
/// (`POST /api/routes/plan`) and saved trips (`POST /api/trips`) on the
/// Roadway API, with an Appwrite JWT. Any failure becomes a
/// [PlannerFailure], so the screen never waits forever.
final class RoadwayApiPlannerRepository implements PlannerRepository {
  RoadwayApiPlannerRepository({
    required this.baseUrl,
    required this.token,
    HttpClient? client,
  }) : _client = client ?? HttpClient();

  final String baseUrl;

  /// Returns a fresh Appwrite JWT.
  final Future<String> Function() token;
  final HttpClient _client;

  @override
  Future<List<PlannerPlace>> search(String query, {GeoPoint? near}) async {
    final Object? json = await _send(
      'GET',
      '/api/geocoding/search',
      query: <String, String>{
        'q': query,
        if (near != null) ...<String, String>{
          'lat': near.latitude.toStringAsFixed(4),
          'lon': near.longitude.toStringAsFixed(4),
        },
      },
    );
    return _parse(() => parsePlaces(json));
  }

  @override
  Future<TripPlan> plan(TripPlanRequest request) async {
    final Object? json = await _send(
      'POST',
      '/api/routes/plan',
      body: encodePlanRequest(request),
      timeout: const Duration(seconds: 40),
    );
    final TripPlan plan = _parse(() => parsePlan(json));
    if (plan.outbound.options.isEmpty) {
      throw const PlannerFailure(PlannerFailureReason.noRoute);
    }
    return plan;
  }

  @override
  Future<void> save(TripDraft draft) async {
    await _send('POST', '/api/trips', body: encodeDraft(draft), trips: true);
  }

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on Object catch (error) {
      throw PlannerFailure(
        PlannerFailureReason.unavailable,
        detail: 'unexpected response: $error',
      );
    }
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    Duration timeout = const Duration(seconds: 15),
    bool trips = false,
  }) async {
    if (baseUrl.isEmpty) {
      throw const PlannerFailure(
        PlannerFailureReason.unavailable,
        detail: 'ROADWAY_API_URL is not configured',
      );
    }
    final Uri uri = Uri.parse(baseUrl)
        .replace(path: path, queryParameters: query);
    final int status;
    final String text;
    try {
      final HttpClientRequest request = await _client
          .openUrl(method, uri)
          .timeout(const Duration(seconds: 10));
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${await token().timeout(const Duration(seconds: 10))}',
      );
      if (body != null) {
        request.headers.contentType = ContentType.json;
        request.write(jsonEncode(body));
      }
      final HttpClientResponse response = await request.close().timeout(
        timeout,
      );
      status = response.statusCode;
      text = await response.transform(utf8.decoder).join().timeout(timeout);
    } on SocketException catch (error) {
      throw PlannerFailure(PlannerFailureReason.offline, detail: error.message);
    } on TimeoutException {
      throw const PlannerFailure(
        PlannerFailureReason.offline,
        detail: 'timeout',
      );
    } on Exception catch (error) {
      // No session token, TLS or HTTP failures.
      throw PlannerFailure(PlannerFailureReason.unavailable, detail: '$error');
    }
    if (status >= 200 && status < 300) {
      if (text.isEmpty) return null;
      try {
        return jsonDecode(text);
      } on FormatException catch (error) {
        throw PlannerFailure(
          PlannerFailureReason.unavailable,
          detail: 'not JSON: ${error.message}',
        );
      }
    }
    throw failureOf(status, text, trips: trips);
  }

  /// Maps an error answer of the API to a [PlannerFailure].
  static PlannerFailure failureOf(
    int status,
    String body, {
    bool trips = false,
  }) {
    _Json error = const <String, Object?>{};
    try {
      if (jsonDecode(body) case final _Json json) error = json;
    } on FormatException {
      // Not JSON: the status says enough.
    }
    final String message = error['error'] as String? ?? '';
    final String? field = error['field'] as String?;
    return switch (status) {
      422 when message.contains('no drivable route') => PlannerFailure(
        PlannerFailureReason.noRoute,
        field: field,
        detail: message,
      ),
      400 || 422 => PlannerFailure(
        PlannerFailureReason.invalid,
        field: field,
        detail: message,
      ),
      409 => PlannerFailure(PlannerFailureReason.limitReached, detail: message),
      // A server without the trips table answers 503 with this code; one
      // that predates saved trips does not know the route at all.
      503 when error['code'] == 'trips_disabled' => PlannerFailure(
        PlannerFailureReason.tripsDisabled,
        detail: message,
      ),
      404 when trips => PlannerFailure(
        PlannerFailureReason.tripsDisabled,
        detail: message,
      ),
      _ => PlannerFailure(
        PlannerFailureReason.unavailable,
        detail: '$status $message',
      ),
    };
  }

  static String _iso(DateTime time) => time.toUtc().toIso8601String();

  static _Json _point(GeoPoint point) => <String, Object?>{
    'lat': point.latitude,
    'lon': point.longitude,
  };

  static GeoPoint _geo(Object? json) {
    final _Json point = json! as _Json;
    return GeoPoint(
      (point['lat']! as num).toDouble(),
      (point['lon']! as num).toDouble(),
    );
  }

  /// The body of `POST /api/routes/plan`. Energy price and toll category are
  /// left to the API's defaults.
  static Map<String, Object?> encodePlanRequest(TripPlanRequest request) =>
      <String, Object?>{
        'origin': _point(request.origin.point),
        'destination': _point(request.destination.point),
        if (request.departure case final DateTime departure)
          'departure': _iso(departure),
        if (request.returnAt case final DateTime back) 'return': _iso(back),
        'vehicle': <String, Object?>{
          'energy': request.vehicle.energy.name,
          'efficiency': request.vehicle.efficiency,
          'capacity': request.vehicle.capacity,
        },
      };

  /// The body of `POST /api/trips`.
  static Map<String, Object?> encodeDraft(TripDraft draft) => <String, Object?>{
    'origin': <String, Object?>{
      'name': draft.origin.name,
      'point': _point(draft.origin.point),
    },
    'destination': <String, Object?>{
      'name': draft.destination.name,
      'point': _point(draft.destination.point),
    },
    'kind': switch (draft.kind) {
      TripKind.oneWay => 'one_way',
      TripKind.roundTrip => 'round_trip',
    },
    'departure': _iso(draft.departure),
    if (draft.returnAt case final DateTime back) 'return': _iso(back),
    'route': draft.route,
    'distance_m': (draft.distance.value * 1000).roundToDouble(),
    'duration_s': draft.duration.inSeconds.toDouble(),
    'cost': draft.cost.units.round(),
    'currency': draft.cost.currency,
  };

  /// Reads the `{"data": [place]}` envelope of the place search.
  static List<PlannerPlace> parsePlaces(Object? json) => <PlannerPlace>[
    for (final Object? item in (json! as _Json)['data'] as List<Object?>? ?? [])
      if (item case final _Json place)
        PlannerPlace(
          id: place['id'] as String? ?? '',
          name: place['name']! as String,
          area: place['place'] as String? ?? '',
          point: _geo(place['point']),
        ),
  ];

  /// Reads the `{"data": plan}` envelope of the trip planner.
  static TripPlan parsePlan(Object? json) {
    final _Json data = (json! as _Json)['data']! as _Json;
    final String currency = data['currency'] as String? ?? 'COP';
    Money money(Object? value) =>
        Money.units((value as num?) ?? 0, currency, fractionDigits: 0);

    LegPlan leg(_Json leg) => LegPlan(
      origin: _geo(leg['origin']),
      destination: _geo(leg['destination']),
      departure: DateTime.parse(leg['departure']! as String),
      options: <RouteOption>[
        for (final Object? item in leg['options'] as List<Object?>? ?? [])
          if (item case final _Json option) _option(option, money),
      ],
    );

    return TripPlan(
      outbound: leg(data['outbound']! as _Json),
      inbound: switch (data['return']) {
        final _Json back => leg(back),
        _ => null,
      },
      currency: currency,
      weatherFrom: switch (data['weather_from']) {
        final String from => DateTime.parse(from),
        _ => null,
      },
      sources: <String>[
        for (final Object? source in data['sources'] as List<Object?>? ?? [])
          if (source case final String text) text,
      ],
    );
  }

  static RouteOption _option(_Json option, Money Function(Object?) money) {
    Duration seconds(Object? value) =>
        Duration(seconds: ((value as num?) ?? 0).round());
    final _Json energy =
        option['energy'] as _Json? ?? const <String, Object?>{};
    final List<Object?>? weather = option['weather'] as List<Object?>?;
    return RouteOption(
      summary: option['summary'] as String? ?? '',
      path: decodePolyline(option['geometry'] as String? ?? ''),
      distance: Kilometers(((option['distance_m'] as num?) ?? 0) / 1000),
      duration: seconds(option['duration_s']),
      typical: option['typical_s'] == null
          ? null
          : seconds(option['typical_s']),
      delay: seconds(option['delay_s']),
      traffic: TrafficLevel.fromKey(option['traffic'] as String?),
      arrival: DateTime.parse(option['arrival']! as String),
      energy: EnergyUse(
        amount: ((energy['amount'] as num?) ?? 0).toDouble(),
        unit: energy['unit'] as String? ?? 'L',
        cost: money(energy['cost']),
        stops: (energy['stops'] as num?)?.toInt() ?? 0,
      ),
      tolls: <TollCharge>[
        for (final Object? item in option['tolls'] as List<Object?>? ?? [])
          if (item case final _Json toll)
            TollCharge(
              name: toll['name'] as String? ?? 'Peaje',
              point: _geo(toll['point']),
              price: toll['price'] == null ? null : money(toll['price']),
            ),
      ],
      tollsTotal: money(option['tolls_total']),
      tollsUnpriced: (option['tolls_unpriced'] as num?)?.toInt() ?? 0,
      cost: money(option['cost']),
      weather: weather == null
          ? null
          : <RouteWeather>[
              for (final Object? item in weather)
                if (item case final _Json stop)
                  RouteWeather(
                    point: _geo(stop['point']),
                    eta: DateTime.parse(stop['eta']! as String),
                    condition: SkyCondition.fromKey(
                      stop['condition'] as String? ?? '',
                    ),
                    description: stop['description'] as String? ?? '',
                    temperature: (stop['temperature_c'] as num?)?.toDouble(),
                    precipitationChance: (stop['precipitation_chance'] as num?)
                        ?.round(),
                    isDay: stop['is_day'] as bool?,
                  ),
            ],
      alerts: <RouteAlert>[
        for (final Object? item in option['alerts'] as List<Object?>? ?? [])
          if (item case final _Json alert)
            RouteAlert(
              kind: alert['kind'] as String? ?? '',
              message: alert['message'] as String? ?? '',
              from: DateTime.parse(alert['from']! as String),
              warning: alert['severity'] == 'warning',
            ),
      ],
      jams: <RouteJam>[
        for (final Object? item in option['jams'] as List<Object?>? ?? [])
          if (item case final _Json jam)
            RouteJam(
              from: (jam['from']! as num).toInt(),
              to: (jam['to']! as num).toInt(),
              level: JamLevel.fromKey(jam['level'] as String?),
            ),
      ],
      fastest: option['fastest'] as bool? ?? false,
      cheapest: option['cheapest'] as bool? ?? false,
    );
  }
}
