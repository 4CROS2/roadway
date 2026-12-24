// The live map only exists with a token, so this runs with
// `flutter test --dart-define=MAPBOX_ACCESS_TOKEN=pk.test test/core/map`.
// The fake platform needs the plugin's implementation contracts.
// ignore_for_file: depend_on_referenced_packages, invalid_use_of_internal_member
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart'
    show Point, Position;
import 'package:mapbox_maps_flutter_platform_interface/mapbox_maps_flutter_platform_interface_internal.dart'
    hide Size;
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';
import 'package:roadway/src/core/ui/map/drive_map.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/core/ui/map/terrain_map.dart' show MapModel;

final class _FakePlatform extends MapboxMapsFlutterPlatform {
  final _FakeMap map = _FakeMap();
  late void Function(MapEvent) send;
  bool _created = false;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    if (invocation.memberName != #buildView) {
      return super.noSuchMethod(invocation);
    }
    send = invocation.namedArguments[#onMapEvent] as void Function(MapEvent);
    if (!_created) {
      _created = true;
      final Function onCreated =
          invocation.namedArguments[#onMapCreated] as Function;
      scheduleMicrotask(() => Function.apply(onCreated, <Object>[map]));
    }
    return const ColoredBox(color: Color(0xFF00FF00));
  }
}

/// Records every call by name.
class _Recorder {
  _Recorder(this.calls);

  final List<Invocation> calls;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    calls.add(invocation);
    return Future<void>.value();
  }
}

class _FakeStyle extends _Recorder implements StylePlatformInterface {
  _FakeStyle(super.calls);
}

class _FakeGestures extends _Recorder
    implements GesturesSettingsPlatformInterface {
  _FakeGestures(super.calls);

  final StreamController<MapContentGestureContext> _events =
      StreamController<MapContentGestureContext>.broadcast();

  @override
  Stream<MapContentGestureContext> get panEvents => _events.stream;
  @override
  Stream<MapContentGestureContext> get zoomEvents => _events.stream;
  @override
  Stream<MapContentGestureContext> get rotateEvents => _events.stream;
  @override
  Stream<MapContentGestureContext> get pitchEvents => _events.stream;
  @override
  Stream<MapKeyboardGestureContext> get keyboardEvents =>
      const Stream<MapKeyboardGestureContext>.empty();
}

class _FakeScaleBar extends _Recorder
    implements ScaleBarSettingsPlatformInterface {
  _FakeScaleBar(super.calls);
}

class _FakeCompass extends _Recorder
    implements CompassSettingsPlatformInterface {
  _FakeCompass(super.calls);
}

class _FakeLogo extends _Recorder implements LogoSettingsPlatformInterface {
  _FakeLogo(super.calls);
}

class _FakeAttribution extends _Recorder
    implements AttributionSettingsPlatformInterface {
  _FakeAttribution(super.calls);
}

class _FakeMap implements MapboxMapPlatformInterface {
  final List<Invocation> calls = <Invocation>[];
  final List<CameraOptions> cameras = <CameraOptions>[];

  /// Holds camera calls back while set.
  Completer<void>? slow;

  @override
  late final StylePlatformInterface style = _FakeStyle(calls);
  @override
  late final GesturesSettingsPlatformInterface gestures = _FakeGestures(calls);
  @override
  late final ScaleBarSettingsPlatformInterface scaleBar = _FakeScaleBar(calls);
  @override
  late final CompassSettingsPlatformInterface compass = _FakeCompass(calls);
  @override
  late final LogoSettingsPlatformInterface logo = _FakeLogo(calls);
  @override
  late final AttributionSettingsPlatformInterface attribution =
      _FakeAttribution(calls);

  @override
  Future<void> setCamera(CameraOptions options) {
    cameras.add(options);
    return slow?.future ?? Future<void>.value();
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  Iterable<Object?> idsOf(Symbol method) => calls
      .where((Invocation call) => call.memberName == method)
      .map((Invocation call) => call.positionalArguments.first);

  int count(Symbol method, Object id) =>
      idsOf(method).where((Object? each) => each == id).length;
}

const DriveMapColors _colors = DriveMapColors(
  route: Color(0xFF2458D8),
  casing: Color(0xFFFFFFFF),
  moderate: Color(0xFFFFA000),
  heavy: Color(0xFFE53935),
  severe: Color(0xFF8E0000),
  label: Color(0xFF000000),
  labelHalo: Color(0xFFFFFFFF),
  sky: Color(0xFFE3EDF6),
  skyHigh: Color(0xFF7DB0EA),
  space: Color(0xFF9CC6F2),
);

const List<GeoPoint> _route = <GeoPoint>[
  GeoPoint(6.2, -75.57),
  GeoPoint(6.21, -75.57),
  GeoPoint(6.21, -75.56),
];

void main() {
  late _FakePlatform platform;
  late ValueNotifier<DrivePose?> pose;
  late int panned;

  setUp(() {
    platform = _FakePlatform();
    MapboxMapsFlutterPlatform.instance = platform;
    pose = ValueNotifier<DrivePose?>(
      const DrivePose(position: GeoPoint(6.202, -75.57), heading: 0, speed: 10),
    );
    panned = 0;
  });

  tearDown(() => pose.dispose());

  Widget map({
    DriveScene scene = const DriveScene(
      route: _route,
      jams: <JamStretch>[JamStretch(points: _route, level: JamLevel.heavy)],
      signs: <DriveSign>[
        DriveSign(
          id: 's',
          kind: RoadSignKind.pothole,
          point: GeoPoint(6.205, -75.57),
        ),
      ],
      weather: <DriveWeatherPin>[
        DriveWeatherPin(id: 'w', point: GeoPoint(6.21, -75.57), label: '24°'),
      ],
      precipitation: DrivePrecipitation.rain,
      precipitationIntensity: 0.5,
    ),
    bool following = true,
    bool overview = false,
    DriveCameraMode mode = DriveCameraMode.horizon,
    ThemeData? theme,
  }) => MaterialApp(
    theme: theme,
    home: DriveMap(
      scene: scene,
      pose: pose,
      colors: _colors,
      vehicleModel: MapModel(
        uri: _uri,
        position: const GeoPoint(0, 0),
        scale: 3,
      ),
      following: following,
      overview: overview,
      mode: mode,
      onPanned: () => panned++,
    ),
  );

  Future<void> frames(WidgetTester tester, int count) async {
    for (int i = 0; i < count; i++) {
      await tester.pump(const Duration(microseconds: 16667));
    }
  }

  Future<void> load(WidgetTester tester, Widget widget) async {
    await tester.pumpWidget(widget);
    await tester.pump();
    platform.send(_styleLoaded);
    await frames(tester, 10);
  }

  void live(String description, WidgetTesterCallback body) => testWidgets(
    description,
    (WidgetTester tester) async {
      await body(tester);
      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 5));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
    skip: Environment().mapboxAccessToken.isEmpty,
  );

  live('fills the style and moves the vehicle with the camera', (
    WidgetTester tester,
  ) async {
    await load(tester, map());
    final _FakeMap fake = platform.map;
    expect(
      fake.idsOf(#addStyleSource),
      containsAll(<String>[
        'drive-dem',
        'drive-route',
        'drive-jams',
        'drive-signs',
        'drive-weather',
        'drive-toll-labels',
        'drive-vehicle',
      ]),
    );
    expect(fake.count(#addStyleSource, 'drive-vehicle'), 1);

    final int cameras = fake.cameras.length;
    final int moves = fake.count(#setStyleSourceProperties, 'drive-vehicle');
    await frames(tester, 30);
    expect(fake.cameras.length - cameras, 30);
    expect(fake.count(#setStyleSourceProperties, 'drive-vehicle') - moves, 30);
    expect(fake.cameras.last.pitch, inInclusiveRange(70, 75));

    // A new style starts over.
    platform.send(_styleLoaded);
    await frames(tester, 10);
    expect(fake.count(#addStyleSource, 'drive-route'), 2);
    expect(fake.count(#addStyleSource, 'drive-vehicle'), 2);
    expect(tester.takeException(), isNull);
  });

  live('only sends what changed in the scene', (WidgetTester tester) async {
    await load(tester, map());
    final _FakeMap fake = platform.map;
    int route() => fake.count(#setStyleSourceProperty, 'drive-route');
    int jams() => fake.count(#setStyleSourceProperty, 'drive-jams');
    final (int, int) before = (route(), jams());
    await tester.pumpWidget(map(scene: const DriveScene(route: _route)));
    await frames(tester, 5);
    expect((route(), jams()), (before.$1, before.$2 + 1));
    expect(
      fake.calls
          .lastWhere((Invocation call) => call.memberName == #setStyleRain)
          .positionalArguments,
      <Object?>[null],
    );
  });

  live('never queues camera calls', (WidgetTester tester) async {
    await load(tester, map());
    final _FakeMap fake = platform.map;
    fake.slow = Completer<void>();
    final int before = fake.cameras.length;
    await frames(tester, 30);
    expect(fake.cameras.length - before, 1);
    fake.slow!.complete();
    fake.slow = null;
    await frames(tester, 2);
    expect(fake.cameras.length - before, greaterThan(1));
  });

  live('lets go of the camera while a finger drags', (
    WidgetTester tester,
  ) async {
    await load(tester, map());
    final _FakeMap fake = platform.map;
    final TestGesture finger = await tester.startGesture(
      const Offset(200, 300),
      kind: PointerDeviceKind.touch,
    );
    await finger.moveBy(const Offset(0, 40));
    await finger.moveBy(const Offset(0, 40));
    expect(panned, 1);
    await tester.pumpWidget(map(following: false));
    final int before = fake.cameras.length;
    await frames(tester, 30);
    await finger.up();
    await frames(tester, 300);
    expect(panned, 1);
    expect(fake.cameras.length, before);

    platform.send(
      CameraChangedEventData(
        timestamp: 0,
        cameraState: CameraState(
          center: Point(coordinates: Position(-75.571, 6.203)),
          padding: MbxEdgeInsets(top: 0, left: 0, bottom: 0, right: 0),
          zoom: 17,
          bearing: 40,
          pitch: 50,
        ),
      ),
    );
    await tester.pumpWidget(map());
    await frames(tester, 1);
    // Back from where it was left, not from where it was last sent.
    expect(fake.cameras[before].zoom, closeTo(17, 0.1));
    expect(fake.cameras[before].pitch, closeTo(50, 1));
  });

  live('frames the route, then goes to the vehicle, then rests', (
    WidgetTester tester,
  ) async {
    pose.value = const DrivePose(position: GeoPoint(6.202, -75.57), heading: 0);
    await load(tester, map(overview: true));
    final _FakeMap fake = platform.map;
    expect(fake.cameras.last.pitch, 45);
    await tester.pumpWidget(map());
    await frames(tester, 600);
    final CameraOptions last = fake.cameras.last;
    final Position center = last.center!.coordinates;
    expect(
      MercatorPoint.fromGeo(
        GeoPoint(center.lat.toDouble(), center.lng.toDouble()),
      ).metersTo(MercatorPoint.fromGeo(pose.value!.position)),
      lessThan(0.5),
    );
    final int calls = fake.cameras.length;
    await frames(tester, 60);
    expect(fake.cameras.length, calls);
    expect(tester.binding.hasScheduledFrame, isFalse);
  });

  live('changes the tilt in place when it is not following', (
    WidgetTester tester,
  ) async {
    await load(tester, map());
    await tester.pumpWidget(map(following: false));
    await frames(tester, 5);
    final int before = platform.map.cameras.length;
    await tester.pumpWidget(
      map(following: false, mode: DriveCameraMode.overhead),
    );
    await frames(tester, 400);
    expect(platform.map.cameras.last.pitch, closeTo(0, 0.05));
    final int after = platform.map.cameras.length;
    expect(after, greaterThan(before));
    await frames(tester, 30);
    expect(platform.map.cameras.length, after);
  });

  live('makes no call after it is gone', (WidgetTester tester) async {
    await tester.pumpWidget(map());
    await tester.pump();
    platform.send(_styleLoaded);
    await tester.pumpWidget(const SizedBox());
    final int before = platform.map.calls.length + platform.map.cameras.length;
    await frames(tester, 30);
    expect(platform.map.calls.length + platform.map.cameras.length, before);
    expect(tester.takeException(), isNull);
  });
}

final StyleLoadedEventData _styleLoaded = StyleLoadedEventData(
  timeInterval: EventTimeInterval(begin: DateTime(2026), end: DateTime(2026)),
);

final Future<Uri> _uri = SynchronousFuture<Uri>(Uri.parse('file:///car.glb'));
