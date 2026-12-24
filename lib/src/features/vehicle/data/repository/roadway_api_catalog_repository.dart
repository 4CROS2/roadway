import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:roadway/src/features/vehicle/domain/entity/catalog_vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/entity/vehicle.dart';
import 'package:roadway/src/features/vehicle/domain/repository/vehicle_catalog_repository.dart';

/// The vehicle catalog of the Roadway API (`/api/catalog/...`), which needs
/// an Appwrite JWT. Makes and models are cached for the session.
final class RoadwayApiCatalogRepository implements VehicleCatalogRepository {
  RoadwayApiCatalogRepository({
    required this.baseUrl,
    required this.token,
    HttpClient? client,
  }) : _client = client ?? HttpClient();

  final String baseUrl;

  /// Returns a fresh Appwrite JWT.
  final Future<String> Function() token;
  final HttpClient _client;

  List<String>? _makes;
  List<String>? _popular;
  final Map<String, List<String>> _models = <String, List<String>>{};

  /// km/L per US mpg.
  static const double _kmPerLitrePerMpg = 0.425144;

  @override
  Future<List<String>> makes() async {
    await _loadMakes();
    return _makes!;
  }

  @override
  Future<List<String>> popularMakes() async {
    await _loadMakes();
    return _popular!;
  }

  /// One request serves both lists for the session.
  Future<void> _loadMakes() async {
    if (_makes != null) return;
    final Object? data = await _get(
      '/api/catalog/makes',
      const <String, String>{},
    );
    _popular = _names(<Object?>[
      for (final Object? item in (data as List<Object?>?) ?? const <Object?>[])
        if ((item as Map<String, Object?>?)?['popular'] == true) item,
    ]);
    _makes = _names(data);
  }

  @override
  Future<List<String>> models({required String make, required int year}) async {
    final String key = '${make.toLowerCase()}|$year';
    return _models[key] ??= _names(
      await _get('/api/catalog/models', <String, String>{
        'make': make,
        'year': '$year',
      }),
    );
  }

  @override
  Future<CatalogSpecs?> specs({
    required String make,
    required String model,
    required int year,
  }) async {
    final Object? data;
    try {
      data = await _get('/api/catalog/specifications', <String, String>{
        'make': make,
        'model': model,
        'year': '$year',
      });
    } on CatalogUnavailable catch (error) {
      // 404: known model without an image or specs.
      if (error.detail == '404') return null;
      rethrow;
    }
    final List<Object?> specs =
        ((data as Map<String, Object?>?)?['specifications']
            as List<Object?>?) ??
        const <Object?>[];
    if (specs.isEmpty) return null;
    final Map<String, Object?> first = specs.first! as Map<String, Object?>;
    final num? mpg = first['combination_mpg'] is num
        ? first['combination_mpg']! as num
        : null;
    return CatalogSpecs(
      energy: switch ((first['fuel_type'] as String? ?? '').toLowerCase()) {
        'gas' || 'gasoline' => EnergySource.gasoline,
        'diesel' => EnergySource.diesel,
        'electricity' || 'electric' => EnergySource.electric,
        _ => null,
      },
      efficiency: mpg == null ? null : mpg * _kmPerLitrePerMpg,
      vehicleClass: first['class'] as String?,
    );
  }

  static List<String> _names(Object? data) => <String>[
    for (final Object? item in (data as List<Object?>?) ?? const <Object?>[])
      if ((item as Map<String, Object?>?)?['name'] case final String name
          when name.trim().isNotEmpty)
        name.trim(),
  ]..sort((String a, String b) => a.toLowerCase().compareTo(b.toLowerCase()));

  Future<Object?> _get(String path, Map<String, String> query) async {
    if (baseUrl.isEmpty) {
      throw const CatalogUnavailable('ROADWAY_API_URL is not configured');
    }
    final Uri uri = Uri.parse(baseUrl)
        .replace(path: path, queryParameters: query.isEmpty ? null : query);
    try {
      final HttpClientRequest request = await _client
          .getUrl(uri)
          .timeout(const Duration(seconds: 10));
      request.headers.set(
        HttpHeaders.authorizationHeader,
        'Bearer ${await token()}',
      );
      final HttpClientResponse response = await request.close().timeout(
        const Duration(seconds: 15),
      );
      final String body = await response.transform(utf8.decoder).join();
      if (response.statusCode != HttpStatus.ok) {
        throw CatalogUnavailable('${response.statusCode}');
      }
      return (jsonDecode(body) as Map<String, Object?>)['data'];
    } on SocketException catch (error) {
      throw CatalogUnavailable(error.message);
    } on TimeoutException {
      throw const CatalogUnavailable('timeout');
    }
  }
}
