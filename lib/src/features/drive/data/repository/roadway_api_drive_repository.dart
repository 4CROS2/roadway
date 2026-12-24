import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/drive/data/source/polyline_encoder.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_repository.dart';

typedef _Json = Map<String, Object?>;

/// Road reports (`/api/reports`) and speed cameras (`/api/cameras/along`)
/// from the Roadway API, with an Appwrite JWT. Any failure becomes a
/// [DriveFailure].
final class RoadwayApiDriveRepository implements DriveRepository {
  RoadwayApiDriveRepository({
    required this.baseUrl,
    required this.token,
    HttpClient? client,
  }) : _client = client ?? HttpClient();

  /// The API answers boxes of up to 12x12 degrees; this reaches almost that,
  /// half to each side of the vehicle.
  static const double _reach = 5.95;

  /// The reach when the whole box has more reports than the API returns:
  /// the ones about 50 km around matter first.
  static const double _shortReach = 0.5;

  /// Around the area, so what stands beside its edge is inside. Degrees.
  static const double _margin = 0.02;

  final String baseUrl;

  /// Returns a fresh Appwrite JWT.
  final Future<String> Function() token;
  final HttpClient _client;

  @override
  Future<RoadReports> reports({
    required List<GeoPoint> area,
    required GeoPoint position,
  }) async {
    Future<Object?> ask(double reach) => _send(
      'GET',
      '/api/reports',
      query: reportsQuery(area, position, reach: reach),
    );
    Object? json = await ask(_reach);
    if (json case {'data': {'truncated': true}}) json = await ask(_shortReach);
    return _parse(() => parseReports(json));
  }

  @override
  Future<RoadReport> report(
    RoadSignKind kind,
    GeoPoint point, {
    double? heading,
  }) async {
    final Object? json = await _send(
      'POST',
      '/api/reports',
      body: <String, Object?>{
        'kind': kind.key,
        'point': _point(point),
        'heading': ?heading,
      },
    );
    return _parse(() => parseReport((json! as _Json)['data']));
  }

  @override
  Future<RoadReport?> vote(
    String id, {
    required bool present,
    required GeoPoint position,
  }) async {
    final Object? json = await _send(
      'POST',
      '/api/reports/${Uri.encodeComponent(id)}/votes',
      body: <String, Object?>{'present': present, 'point': _point(position)},
      // Here it is the report that is missing, not the feature.
      missingIsNull: true,
    );
    if (json == null) return null;
    return _parse(() => parseReport((json as _Json)['data']));
  }

  @override
  Future<List<SpeedCamera>> camerasAlong(List<GeoPoint> route) async {
    final Object? json = await _send(
      'POST',
      '/api/cameras/along',
      body: <String, Object?>{'geometry': encodePolyline(route)},
    );
    return _parse(() => parseCameras(json));
  }

  /// The box of [area], cut to what the API accepts around [position].
  static Map<String, String> reportsQuery(
    List<GeoPoint> area,
    GeoPoint position, {
    double reach = _reach,
  }) {
    double south = position.latitude;
    double north = position.latitude;
    double west = position.longitude;
    double east = position.longitude;
    for (final GeoPoint point in area) {
      south = math.min(south, point.latitude);
      north = math.max(north, point.latitude);
      west = math.min(west, point.longitude);
      east = math.max(east, point.longitude);
    }
    double low(double value, double center, double limit) =>
        math.max(math.max(value - _margin, center - reach), -limit);
    double high(double value, double center, double limit) =>
        math.min(math.min(value + _margin, center + reach), limit);
    return <String, String>{
      'south': low(south, position.latitude, 90).toStringAsFixed(5),
      'west': low(west, position.longitude, 180).toStringAsFixed(5),
      'north': high(north, position.latitude, 90).toStringAsFixed(5),
      'east': high(east, position.longitude, 180).toStringAsFixed(5),
      'lat': position.latitude.toStringAsFixed(6),
      'lon': position.longitude.toStringAsFixed(6),
    };
  }

  /// Reads the `{"data": {"visible": [r], "to_verify": [r]}}` envelope.
  static RoadReports parseReports(Object? json) {
    final _Json data = (json! as _Json)['data']! as _Json;
    List<RoadReport> list(String key) => <RoadReport>[
      for (final Object? item in data[key] as List<Object?>? ?? const [])
        parseReport(item),
    ];
    return RoadReports(visible: list('visible'), toVerify: list('to_verify'));
  }

  static RoadReport parseReport(Object? json) {
    final _Json report = json! as _Json;
    return RoadReport(
      id: report['id']! as String,
      kind: RoadSignKind.fromKey(report['kind'] as String?),
      point: _geo(report['point']),
      createdAt:
          DateTime.tryParse(report['created_at'] as String? ?? '') ??
          DateTime.fromMillisecondsSinceEpoch(0),
      confirmed: report['status'] == 'confirmed',
      mine: report['mine'] as bool? ?? false,
      confirmations: (report['confirmations'] as num?)?.toInt() ?? 0,
      expiresAt: DateTime.tryParse(report['expires_at'] as String? ?? ''),
    );
  }

  /// Reads the `{"data": [camera]}` envelope.
  static List<SpeedCamera> parseCameras(Object? json) => <SpeedCamera>[
    for (final Object? item
        in (json! as _Json)['data'] as List<Object?>? ?? const [])
      if (item case final _Json camera)
        SpeedCamera(
          id: '${camera['id']}',
          point: _geo(camera['point']),
          speedLimit: (camera['speed_limit'] as num?)?.toInt(),
        ),
  ];

  /// Maps an error answer of the API to a [DriveFailure].
  static DriveFailure failureOf(int status, String body) {
    _Json error = const <String, Object?>{};
    try {
      if (jsonDecode(body) case final _Json json) error = json;
    } on FormatException {
      // Not JSON: the status says enough.
    }
    final String detail = '$status ${error['error'] ?? ''}'.trim();
    return DriveFailure(switch (status) {
      // An older server does not know these routes at all.
      404 => DriveFailureReason.disabled,
      422 when error['code'] == 'too_far' => DriveFailureReason.tooFar,
      429 => DriveFailureReason.limitReached,
      503 when error['code'] == 'reports_disabled' =>
        DriveFailureReason.disabled,
      _ => DriveFailureReason.unavailable,
    }, detail);
  }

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

  T _parse<T>(T Function() parse) {
    try {
      return parse();
    } on Object catch (error) {
      throw DriveFailure(
        DriveFailureReason.unavailable,
        'unexpected response: $error',
      );
    }
  }

  Future<Object?> _send(
    String method,
    String path, {
    Map<String, String>? query,
    Object? body,
    bool missingIsNull = false,
  }) async {
    if (baseUrl.isEmpty) {
      throw const DriveFailure(
        DriveFailureReason.unavailable,
        'ROADWAY_API_URL is not configured',
      );
    }
    final Uri uri = Uri.parse(baseUrl)
        .replace(path: path, queryParameters: query);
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
        const Duration(seconds: 15),
      );
      final String text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(const Duration(seconds: 15));
      if (missingIsNull && response.statusCode == HttpStatus.notFound) {
        return null;
      }
      if (response.statusCode < 200 || response.statusCode >= 300) {
        throw failureOf(response.statusCode, text);
      }
      return text.isEmpty ? null : jsonDecode(text);
    } on DriveFailure {
      rethrow;
    } on SocketException catch (error) {
      throw DriveFailure(DriveFailureReason.offline, error.message);
    } on TimeoutException {
      throw const DriveFailure(DriveFailureReason.offline, 'timeout');
    } on Exception catch (error) {
      // No session token, TLS or malformed answers.
      throw DriveFailure(DriveFailureReason.unavailable, '$error');
    }
  }
}
