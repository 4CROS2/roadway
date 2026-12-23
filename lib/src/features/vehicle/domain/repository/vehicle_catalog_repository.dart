import 'package:roadway/src/features/vehicle/domain/entity/catalog_vehicle.dart';

/// Makes, models and specifications to pick a vehicle from.
abstract interface class VehicleCatalogRepository {
  Future<List<String>> makes();

  Future<List<String>> models({required String make, required int year});

  Future<CatalogSpecs?> specs({
    required String make,
    required String model,
    required int year,
  });
}

/// The catalog cannot answer right now.
final class CatalogUnavailable implements Exception {
  const CatalogUnavailable([this.detail]);

  final String? detail;

  @override
  String toString() => 'CatalogUnavailable(${detail ?? ''})';
}
