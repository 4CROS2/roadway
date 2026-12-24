import 'dart:async';

import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/state/status.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/repository/drive_repository.dart';
import 'package:roadway/src/features/drive/domain/usecase/drive_usecase.dart';
import 'package:roadway/src/features/drive/presentation/cubit/drive_cubit.dart';
import 'package:roadway/src/features/location/domain/repository/location_repository.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';

import '../planner/planner_fakes.dart' show FakePlannerRepository, guatape;
import 'drive_fakes.dart';

const Duration never = Duration(hours: 1);

void main() {
  late FakeDriveRepository repository;
  late FakeDevice device;
  late FakePlannerRepository planner;
  late DateTime now;

  final RouteOption road = route(straight(10000));

  /// From where the driver left [road] to its end, by another way.
  final RouteOption other = route(<GeoPoint>[at(1000, 100), at(1000, 5000)]);

  setUp(() {
    repository = FakeDriveRepository();
    device = FakeDevice();
    planner = FakePlannerRepository();
    now = start;
  });

  DriveCubit build({
    Duration reportsEvery = never,
    Duration trafficEvery = never,
    Duration retryAfter = never,
  }) => DriveCubit(
    usecase: DriveUsecase(
      repository: repository,
      location: device,
      source: device,
      planner: planner,
    ),
    clock: () => now,
    reportsEvery: reportsEvery,
    trafficEvery: trafficEvery,
    retryAfter: retryAfter,
  );

  Future<void> settle([int milliseconds = 0]) =>
      Future<void>.delayed(Duration(milliseconds: milliseconds));

  /// The device moves; a second goes by.
  void move(double east, {double north = 0, double heading = 90}) {
    now = now.add(const Duration(seconds: 1));
    device.fixes.add(fix(east, north: north, heading: heading));
  }

  /// Leaves the road northwards at 1000 m, for long enough to be sure.
  void leave() {
    move(1000);
    for (int i = 0; i < 6; i++) {
      move(1000, north: 70.0 + i * 15, heading: 0);
    }
  }

  Future<void> depart(DriveCubit cubit) async {
    cubit.prepare(request, road);
    await settle();
    await cubit.start();
  }

  group('before leaving', () {
    blocTest<DriveCubit, DriveState>(
      'shows the route, then its cameras and reports',
      setUp: () {
        repository.cameras = <SpeedCamera>[
          SpeedCamera(id: 'c', point: at(2000)),
        ];
        repository.answer = RoadReports(
          visible: <RoadReport>[
            roadReport('ok', at(3000), confirmed: true),
            roadReport('rumour', at(3500)),
            roadReport(
              'old',
              at(4000),
              confirmed: true,
              expiresAt: start.subtract(const Duration(minutes: 1)),
            ),
          ],
        );
      },
      build: build,
      act: (DriveCubit cubit) async {
        cubit.prepare(request, road);
        await settle();
        expect(device.followed, isFalse);
      },
      verify: (DriveCubit cubit) {
        expect(cubit.state.status, DriveStatus.ready);
        expect(cubit.state.route, road);
        expect(cubit.state.cameras.single.id, 'c');
        expect(cubit.state.reports.visible.single.id, 'ok');
      },
    );

    blocTest<DriveCubit, DriveState>(
      'a refused permission says why and can be asked again',
      setUp: () => device.unavailable = LocationUnavailable.denied,
      build: build,
      act: (DriveCubit cubit) async {
        await depart(cubit);
        expect(cubit.state.status, DriveStatus.ready);
        expect(cubit.state.locationUnavailable, LocationUnavailable.denied);
        device.unavailable = null;
        await cubit.start();
        expect(device.followed, isTrue);
      },
      verify: (DriveCubit cubit) {
        expect(cubit.state.status, DriveStatus.driving);
        expect(cubit.state.locationUnavailable, isNull);
      },
    );

    blocTest<DriveCubit, DriveState>(
      'failing cameras and reports do not stop the drive',
      setUp: () {
        repository.camerasFailure = const DriveFailure(
          DriveFailureReason.unavailable,
        );
        repository.reportsFailure = const DriveFailure(
          DriveFailureReason.disabled,
        );
      },
      build: () => build(reportsEvery: const Duration(milliseconds: 10)),
      act: (DriveCubit cubit) async {
        await depart(cubit);
        move(500);
        repository.camerasFailure = null;
        await settle(35);
      },
      verify: (DriveCubit cubit) {
        expect(cubit.state.progress!.travelled.value, closeTo(0.5, 0.001));
        expect(cubit.state.message, isNull);
        // Reports are off on this server; cameras were worth another try.
        expect(repository.reportsAsked, 1);
        expect(repository.camerasAsked, 2);
      },
    );

    blocTest<DriveCubit, DriveState>(
      'stopping while the permission is asked does not start',
      setUp: () => device.permissionGate = Completer<void>(),
      build: build,
      act: (DriveCubit cubit) async {
        cubit.prepare(request, road);
        final Future<void> starting = cubit.start();
        cubit.stop();
        device.permissionGate!.complete();
        await starting;
        expect(device.followed, isFalse);
      },
      verify: (DriveCubit cubit) => expect(cubit.state, const DriveState()),
    );
  });

  group('driving', () {
    blocTest<DriveCubit, DriveState>(
      'warns about what is ahead',
      setUp: () => repository.cameras = <SpeedCamera>[
        SpeedCamera(id: 'c', point: at(1200), speedLimit: 50),
      ],
      build: build,
      act: (DriveCubit cubit) async {
        await depart(cubit);
        move(1000);
      },
      verify: (DriveCubit cubit) {
        expect(cubit.state.alert!.id, 'c');
        expect(cubit.state.pose!.heading, closeTo(90, 0.01));
        expect(cubit.state.pose!.speed, 15);
      },
    );

    blocTest<DriveCubit, DriveState>(
      'arrives and stops following',
      build: () => build(reportsEvery: const Duration(milliseconds: 5)),
      act: (DriveCubit cubit) async {
        await depart(cubit);
        move(9900);
        move(9950);
        await settle();
        repository.reportsAsked = 0;
        await settle(20);
        expect(device.followed, isFalse);
      },
      verify: (DriveCubit cubit) {
        expect(cubit.state.status, DriveStatus.arrived);
        expect(repository.reportsAsked, 0);
      },
    );

    blocTest<DriveCubit, DriveState>(
      'stop ends everything and ignores late answers',
      setUp: () => repository.cameras = <SpeedCamera>[
        SpeedCamera(id: 'c', point: at(1200)),
      ],
      build: () => build(reportsEvery: const Duration(milliseconds: 5)),
      act: (DriveCubit cubit) async {
        await depart(cubit);
        repository.camerasGate = Completer<void>();
        planner.gate = Completer<void>();
        planner.planAnswer = planOf(<RouteOption>[other]);
        leave();
        cubit.stop();
        repository.reportsAsked = 0;
        planner.gate!.complete();
        repository.camerasGate!.complete();
        await settle(20);
        expect(device.followed, isFalse);
      },
      verify: (DriveCubit cubit) {
        expect(cubit.state, const DriveState());
        expect(repository.reportsAsked, 0);
      },
    );

    blocTest<DriveCubit, DriveState>(
      'looks for the position again when the device stops giving it',
      build: () => build(retryAfter: const Duration(milliseconds: 5)),
      act: (DriveCubit cubit) async {
        await depart(cubit);
        device.unavailable = LocationUnavailable.serviceOff;
        device.fixes.addError(Exception('off'));
        await settle(8);
        expect(cubit.state.locationUnavailable, LocationUnavailable.serviceOff);
        device.unavailable = null;
        await settle(15);
        move(500);
      },
      verify: (DriveCubit cubit) {
        expect(cubit.state.locationUnavailable, isNull);
        expect(cubit.state.pose, isNotNull);
      },
    );
  });

  group('new routes', () {
    blocTest<DriveCubit, DriveState>(
      'leaving the route plans another one from there, once',
      setUp: () {
        planner.gate = Completer<void>();
        planner.planAnswer = planOf(<RouteOption>[other]);
      },
      build: build,
      act: (DriveCubit cubit) async {
        await depart(cubit);
        leave();
        move(1000, north: 160, heading: 0);
        expect(cubit.state.rerouting, isTrue);
        expect(planner.planned, hasLength(1));
        planner.gate!.complete();
        await settle();
      },
      verify: (DriveCubit cubit) {
        expect(planner.planned.single.destination, guatape);
        expect(planner.planned.single.origin.isCurrent, isTrue);
        expect(planner.planned.single.departure, isNull);
        expect(cubit.state.route, other);
        expect(cubit.state.rerouting, isFalse);
        expect(cubit.state.request, request);
        expect(cubit.state.progress!.travelled.value, closeTo(1.06, 0.01));
        expect(repository.camerasAsked, 2);
      },
    );

    blocTest<DriveCubit, DriveState>(
      'a failed plan is tried again',
      setUp: () => planner.planAnswer = const PlannerFailure(
        PlannerFailureReason.offline,
      ),
      build: () => build(retryAfter: const Duration(milliseconds: 10)),
      act: (DriveCubit cubit) async {
        await depart(cubit);
        leave();
        await settle();
        expect(cubit.state.rerouting, isTrue);
        planner.planAnswer = planOf(<RouteOption>[other]);
        await settle(25);
      },
      verify: (DriveCubit cubit) {
        expect(planner.planned, hasLength(2));
        expect(cubit.state.route, other);
        expect(cubit.state.rerouting, isFalse);
      },
    );

    blocTest<DriveCubit, DriveState>(
      'going back to the route keeps it',
      setUp: () {
        planner.gate = Completer<void>();
        planner.planAnswer = planOf(<RouteOption>[other]);
      },
      build: build,
      act: (DriveCubit cubit) async {
        await depart(cubit);
        leave();
        move(1100);
        expect(cubit.state.rerouting, isFalse);
        planner.gate!.complete();
        await settle();
      },
      verify: (DriveCubit cubit) => expect(cubit.state.route, road),
    );

    final RouteOption slower = route(<GeoPoint>[
      at(1000),
      at(10000),
    ], duration: const Duration(minutes: 20));

    blocTest<DriveCubit, DriveState>(
      'traffic refreshes the same route silently',
      setUp: () => planner.planAnswer = planOf(<RouteOption>[other, slower]),
      build: () => build(trafficEvery: const Duration(milliseconds: 20)),
      act: (DriveCubit cubit) async {
        await depart(cubit);
        move(1000);
        await settle(30);
      },
      verify: (DriveCubit cubit) {
        expect(cubit.state.route, slower);
        expect(cubit.state.progress!.timeLeft, const Duration(minutes: 20));
        expect(cubit.state.progress!.travelled.value, closeTo(1, 0.001));
        expect(cubit.state.rerouting, isFalse);
      },
    );

    blocTest<DriveCubit, DriveState>(
      'traffic never changes the route the driver chose',
      setUp: () => planner.planAnswer = planOf(<RouteOption>[other]),
      build: () => build(trafficEvery: const Duration(milliseconds: 20)),
      act: (DriveCubit cubit) async {
        await depart(cubit);
        move(1000);
        await settle(30);
      },
      verify: (DriveCubit cubit) {
        expect(planner.planned, isNotEmpty);
        expect(cubit.state.route, road);
      },
    );
  });

  group('reports', () {
    blocTest<DriveCubit, DriveState>(
      'sends one from where the vehicle is and shows it',
      build: build,
      act: (DriveCubit cubit) async {
        await depart(cubit);
        move(1000, north: 10);
        await cubit.report(RoadSignKind.landslide);
        await settle();
        move(1010);
      },
      verify: (DriveCubit cubit) {
        expect(repository.sent.single.$1, RoadSignKind.landslide);
        expect(repository.sent.single.$2.latitude, 0);
        expect(cubit.state.reportStatus, Status.ready);
        expect(
          cubit.state.message,
          'Gracias. Lo mostraremos cuando otros viajeros lo confirmen.',
        );
        expect(cubit.state.reports.visible.single.mine, isTrue);
        expect(cubit.state.alert, isNull);
        expect(cubit.state.toVerify, isNull);
      },
    );

    blocTest<DriveCubit, DriveState>(
      'says why one was not sent, and forgets it',
      setUp: () => repository.reportFailure = const DriveFailure(
        DriveFailureReason.limitReached,
      ),
      build: build,
      act: (DriveCubit cubit) async {
        await depart(cubit);
        move(1000);
        await cubit.report(RoadSignKind.police);
        expect(cubit.state.reportStatus, Status.failure);
        expect(
          cubit.state.message,
          'Has enviado muchos reportes seguidos. Inténtalo más tarde.',
        );
        cubit.clearMessage();
      },
      verify: (DriveCubit cubit) => expect(cubit.state.message, isNull),
    );

    group('of others', () {
      final RoadReport pending = roadReport('p', at(1100));
      final RoadReport known = roadReport('k', at(1100), confirmed: true);

      blocTest<DriveCubit, DriveState>(
        'unconfirmed are asked about once, never warned about',
        setUp: () {
          repository.answer = RoadReports(toVerify: <RoadReport>[pending]);
          repository.voted = pending;
        },
        build: build,
        act: (DriveCubit cubit) async {
          await depart(cubit);
          move(1000);
          expect(cubit.state.toVerify, pending);
          expect(cubit.state.alert, isNull);
          await cubit.verify(present: true);
          await settle();
          move(1050);
        },
        verify: (DriveCubit cubit) {
          expect(repository.votes, <(String, bool)>[('p', true)]);
          expect(cubit.state.toVerify, isNull);
          expect(cubit.state.message, 'Gracias por confirmarlo.');
        },
      );

      blocTest<DriveCubit, DriveState>(
        'a vote that takes one down removes it at once',
        setUp: () {
          repository.answer = RoadReports(visible: <RoadReport>[known]);
          repository.voted = roadReport('k', at(1100), expiresAt: start);
        },
        build: build,
        act: (DriveCubit cubit) async {
          await depart(cubit);
          move(1000);
          expect(cubit.state.alert!.id, 'k');
          expect(cubit.state.toVerify, isNull);
          await settle();
          move(1120);
          expect(cubit.state.toVerify, known);
          repository.reportsFailure = const DriveFailure(
            DriveFailureReason.offline,
          );
          await cubit.verify(present: false);
        },
        verify: (DriveCubit cubit) {
          expect(cubit.state.reports.visible, isEmpty);
          expect(cubit.state.message, 'Gracias. Ya no lo mostraremos.');
        },
      );

      blocTest<DriveCubit, DriveState>(
        'one already gone is dropped without a word',
        setUp: () =>
            repository.answer = RoadReports(toVerify: <RoadReport>[pending]),
        build: build,
        act: (DriveCubit cubit) async {
          await depart(cubit);
          move(1000);
          await settle();
          await cubit.verify(present: false);
        },
        verify: (DriveCubit cubit) {
          expect(cubit.state.reports.toVerify, isEmpty);
          expect(cubit.state.message, isNull);
        },
      );

      blocTest<DriveCubit, DriveState>(
        'a vote from too far says so',
        setUp: () {
          repository.answer = RoadReports(toVerify: <RoadReport>[pending]);
          repository.voteFailure = const DriveFailure(
            DriveFailureReason.tooFar,
          );
        },
        build: build,
        act: (DriveCubit cubit) async {
          await depart(cubit);
          move(1000);
          await cubit.verify(present: true);
        },
        verify: (DriveCubit cubit) => expect(
          cubit.state.message,
          'Ya estás demasiado lejos para confirmar esta novedad.',
        ),
      );

      blocTest<DriveCubit, DriveState>(
        'expire while driving',
        setUp: () => repository.answer = RoadReports(
          visible: <RoadReport>[
            roadReport(
              'k',
              at(1100),
              confirmed: true,
              expiresAt: start.add(const Duration(seconds: 2)),
            ),
          ],
        ),
        build: build,
        act: (DriveCubit cubit) async {
          await depart(cubit);
          move(1000);
          expect(cubit.state.alert, isNotNull);
          move(1015);
        },
        verify: (DriveCubit cubit) {
          expect(cubit.state.reports.visible, isEmpty);
          expect(cubit.state.alert, isNull);
        },
      );
    });
  });

  blocTest<DriveCubit, DriveState>(
    'the view changes on its own',
    build: build,
    act: (DriveCubit cubit) => cubit
      ..toggleMode()
      ..toggleGyroscope()
      ..panned()
      ..recenter(),
    expect: () => const <DriveState>[
      DriveState(mode: DriveCameraMode.overhead),
      DriveState(mode: DriveCameraMode.overhead, gyroscope: true),
      DriveState(
        mode: DriveCameraMode.overhead,
        gyroscope: true,
        following: false,
      ),
      DriveState(mode: DriveCameraMode.overhead, gyroscope: true),
    ],
  );

  blocTest<DriveCubit, DriveState>(
    'says once that an approximate location is not enough',
    build: build,
    act: (DriveCubit cubit) async {
      cubit.prepare(request, road);
      await cubit.start();
      cubit.clearMessage();
      device.fixes
        ..add(fix(0, accuracy: 3000))
        ..add(fix(0, accuracy: 3000));
    },
    verify: (DriveCubit cubit) {
      expect(cubit.state.message, contains('ubicación precisa'));
      expect(cubit.state.pose, isNull);
    },
  );
}
