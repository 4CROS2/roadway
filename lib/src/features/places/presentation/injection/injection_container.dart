import 'dart:async';

import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/auth/domain/repository/auth_repository.dart';
import 'package:roadway/src/features/location/presentation/cubit/vehicle_location_cubit.dart';
import 'package:roadway/src/features/places/data/repository/roadway_api_places_repository.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';
import 'package:roadway/src/features/places/domain/repository/places_repository.dart';
import 'package:roadway/src/features/places/presentation/cubit/places_cubit.dart';

/// What a places screen searches: a category, around [center] (named
/// [centerName]) or, without one, around the traveller.
final class PlacesRequest {
  const PlacesRequest({required this.category, this.center, this.centerName});

  final PlaceCategory category;
  final GeoPoint? center;
  final String? centerName;
}

void initializePlacesDependencies() {
  sl
    ..registerLazySingleton<PlacesRepository>(
      () => RoadwayApiPlacesRepository(
        baseUrl: Environment().roadwayApiUrl,
        token: sl<AuthRepository>().apiToken,
      ),
    )
    ..registerFactoryParam<PlacesCubit, PlacesRequest, void>(
      (PlacesRequest request, _) => PlacesCubit(
        repository: sl<PlacesRepository>(),
        category: request.category,
        center: request.center,
        centerName: request.centerName,
        locate: locateTraveller,
      ),
    );
}

/// The traveller's position from the shared location cubit: the last fix,
/// or the first one after asking for it; null when the device gives none
/// within a few seconds.
Future<GeoPoint?> locateTraveller() async {
  final VehicleLocationCubit location = sl<VehicleLocationCubit>();
  if (location.state case VehicleLocated(:final spot)) return spot.position;
  final Future<VehicleLocationState> settled = location.stream.firstWhere(
    (VehicleLocationState state) => state is! VehicleLocationPending,
  );
  unawaited(location.start());
  try {
    return switch (await settled.timeout(const Duration(seconds: 15))) {
      VehicleLocated(:final spot) => spot.position,
      _ => null,
    };
  } on Object {
    return null;
  }
}
