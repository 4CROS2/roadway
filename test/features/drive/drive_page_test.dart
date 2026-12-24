import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/platform/haptics.dart';
import 'package:roadway/src/features/drive/domain/entity/road_report.dart';
import 'package:roadway/src/features/drive/domain/usecase/drive_usecase.dart';
import 'package:roadway/src/features/drive/presentation/cubit/drive_cubit.dart';
import 'package:roadway/src/features/drive/presentation/page/drive_page.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_report.dart';
import 'package:roadway/src/features/weather/domain/repository/weather_repository.dart';
import 'package:roadway/src/features/weather/presentation/cubit/weather_cubit.dart';

import '../planner/planner_fakes.dart' show FakePlannerRepository;
import 'drive_fakes.dart';

final class _NoHaptics implements Haptics {
  @override
  void impact() {}
  @override
  void selection() {}
}

final class _NoWeather implements WeatherRepository {
  @override
  Future<WeatherReport> at(GeoPoint point) =>
      throw const WeatherUnavailable('test');
}

void main() {
  late FakeDriveRepository repository;
  late FakeDevice device;
  late DriveCubit drive;
  late DateTime now;

  setUp(() {
    repository = FakeDriveRepository();
    device = FakeDevice();
    now = start;
    drive = DriveCubit(
      usecase: DriveUsecase(
        repository: repository,
        location: device,
        source: device,
        planner: FakePlannerRepository(),
      ),
      clock: () => now,
    );
    sl
      ..registerSingleton<Haptics>(_NoHaptics())
      ..registerSingleton<DriveCubit>(drive)
      ..registerSingleton<WeatherCubit>(
        WeatherCubit(repository: _NoWeather(), clock: () => now),
      );
  });

  tearDown(() async {
    await sl<WeatherCubit>().close();
    await drive.close();
    await sl.reset();
  });

  void move(double east) {
    now = now.add(const Duration(seconds: 1));
    device.fixes.add(fix(east));
  }

  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  for (final Size size in const <Size>[Size(360, 640), Size(844, 390)]) {
    testWidgets('leaves, warns and asks on ${size.width}x${size.height}', (
      WidgetTester tester,
    ) async {
      tester.view
        ..physicalSize = size
        ..devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      repository
        ..cameras = <SpeedCamera>[
          SpeedCamera(id: '1', point: at(1000), speedLimit: 80),
        ]
        ..answer = RoadReports(
          toVerify: <RoadReport>[
            roadReport('p', at(3000), kind: RoadSignKind.pothole),
          ],
        );
      drive.prepare(request, route(straight(10000)));
      await tester.pumpWidget(const MaterialApp(home: DrivePage()));
      await settle(tester);

      expect(find.text('Iniciar viaje'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Iniciar viaje'));
      await settle(tester);
      expect(find.text('Esperando el GPS'), findsOneWidget);

      move(750);
      await settle(tester);
      expect(find.text('A 250 m'), findsOneWidget);
      expect(find.text('Cámara de velocidad · 80 km/h'), findsOneWidget);
      expect(find.text('Llegada'), findsOneWidget);
      expect(tester.takeException(), isNull);

      for (double east = 800; east <= 3000; east += 100) {
        move(east);
      }
      await settle(tester);
      expect(find.text('Hueco en la vía: ¿lo viste?'), findsOneWidget);
      expect(tester.takeException(), isNull);
      await tester.tap(find.text('Sí, ahí está'));
      await settle(tester);
      expect(repository.votes, <(String, bool)>[('p', true)]);
      expect(find.text('Hueco en la vía: ¿lo viste?'), findsNothing);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(drive.state.status, DriveStatus.idle);
    });
  }
}
