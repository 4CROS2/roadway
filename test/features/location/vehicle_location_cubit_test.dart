import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/location/domain/entity/street_map.dart';
import 'package:roadway/src/features/location/domain/entity/vehicle_spot.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';
import 'package:roadway/src/features/location/domain/usecase/vehicle_location_usecase.dart';
import 'package:roadway/src/features/location/presentation/cubit/vehicle_location_cubit.dart';

final class _Device implements LocationRepository {
  final StreamController<GeoFix> fixes = StreamController<GeoFix>.broadcast();

  @override
  Future<LocationUnavailable?> ensurePermission() async => null;

  @override
  Stream<GeoFix> watch() => fixes.stream;
}

final class _NoStreets implements MapFeaturesRepository {
  @override
  Future<StreetMap> around(GeoPoint point, {double radius = 120}) async =>
      StreetMap.empty;
}

const GeoFix _here = GeoFix(position: GeoPoint(6.2, -75.5));
const GeoFix _there = GeoFix(position: GeoPoint(6.3, -75.5));

Matcher _at(GeoFix fix) => isA<VehicleLocated>().having(
  (VehicleLocated state) => state.spot.reported,
  'reported',
  fix.position,
);

void main() {
  late _Device device;

  setUp(() => device = _Device());

  VehicleLocationCubit build() => VehicleLocationCubit(
    usecase: VehicleLocationUsecase(location: device, features: _NoStreets()),
  );

  blocTest<VehicleLocationCubit, VehicleLocationState>(
    'pausing lets go of the device at once and resuming follows it again',
    build: build,
    act: (VehicleLocationCubit cubit) async {
      await cubit.start();
      device.fixes.add(_here);
      await pumpEventQueue();
      await cubit.pause();
      expect(device.fixes.hasListener, isFalse);
      await cubit.start();
      expect(device.fixes.hasListener, isFalse);
      await cubit.resume();
      device.fixes.add(_there);
      await pumpEventQueue();
    },
    expect: () => <Matcher>[_at(_here), _at(_there)],
  );

  blocTest<VehicleLocationCubit, VehicleLocationState>(
    'pausing while asking for permission does not start following',
    build: build,
    act: (VehicleLocationCubit cubit) async {
      final Future<void> starting = cubit.start();
      await cubit.pause();
      await starting;
    },
    expect: () => const <VehicleLocationState>[],
    verify: (_) => expect(device.fixes.hasListener, isFalse),
  );

  blocTest<VehicleLocationCubit, VehicleLocationState>(
    'resuming does not start what was never started',
    build: build,
    act: (VehicleLocationCubit cubit) async {
      await cubit.pause();
      await cubit.resume();
    },
    expect: () => const <VehicleLocationState>[],
    verify: (_) => expect(device.fixes.hasListener, isFalse),
  );
}
