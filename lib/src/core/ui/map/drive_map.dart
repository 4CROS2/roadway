import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart'
    hide Size, Visibility;
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/geo/mapbox_static_map.dart';
import 'package:roadway/src/core/ui/map/drive/call_gate.dart';
import 'package:roadway/src/core/ui/map/drive/camera_frame.dart';
import 'package:roadway/src/core/ui/map/drive/critical_spring.dart';
import 'package:roadway/src/core/ui/map/drive/drive_camera_rig.dart';
import 'package:roadway/src/core/ui/map/drive/drive_layers.dart';
import 'package:roadway/src/core/ui/map/drive/gyro_listener.dart';
import 'package:roadway/src/core/ui/map/drive/gyro_look.dart';
import 'package:roadway/src/core/ui/map/drive/mercator_point.dart';
import 'package:roadway/src/core/ui/map/drive/route_framing.dart';
import 'package:roadway/src/core/ui/map/drive/route_track.dart';
import 'package:roadway/src/core/ui/map/drive/vehicle_tracker.dart';
import 'package:roadway/src/core/ui/map/drive_scene.dart';
import 'package:roadway/src/core/ui/map/map_overlay.dart';
import 'package:roadway/src/core/ui/map/static_map_layer.dart';
import 'package:roadway/src/core/ui/map/terrain_map.dart' show MapModel;

/// The full-screen 3D driving map. One ticker moves the vehicle and the camera
/// together, so everything glides between GPS fixes. Without a Mapbox token,
/// or where Mapbox does not run, it shows the route over a procedural relief.
class DriveMap extends StatefulWidget {
  const DriveMap({
    super.key,
    required this.scene,
    required this.pose,
    required this.colors,
    this.vehicleModel,
    this.mode = DriveCameraMode.horizon,
    this.following = true,
    this.gyroscope = false,
    this.overview = false,
    this.padding = EdgeInsets.zero,
    this.onPanned,
  });

  final DriveScene scene;

  /// The vehicle's latest fix. The map glides between fixes on its own.
  final ValueListenable<DrivePose?> pose;
  final DriveMapColors colors;

  /// The vehicle's .glb and scale; its position and bearing are ignored, the
  /// ones of [pose] are used.
  final MapModel? vehicleModel;
  final DriveCameraMode mode;

  /// The camera keeps the vehicle in view, turned to its heading. False
  /// leaves it where the traveller dragged it.
  final bool following;

  /// Turning the device looks around.
  final bool gyroscope;

  /// Frames the whole route instead of the vehicle (before leaving).
  final bool overview;

  /// Space covered by panels: ornaments and the focus point stay clear of it.
  final EdgeInsets padding;

  /// The traveller moved the map by hand.
  final VoidCallback? onPanned;

  static bool get _isSupported =>
      Environment().mapboxAccessToken.isNotEmpty &&
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.android);

  @override
  State<DriveMap> createState() => _DriveMapState();
}

class _DriveMapState extends State<DriveMap> {
  @override
  Widget build(BuildContext context) => DriveMap._isSupported
      ? _LiveDriveMap(config: widget)
      : _DriveMapPlaceholder(config: widget);
}

/// The route and the vehicle over the relief, standing still.
class _DriveMapPlaceholder extends StatelessWidget {
  const _DriveMapPlaceholder({required this.config});

  final DriveMap config;

  @override
  Widget build(BuildContext context) {
    final DriveMapColors colors = config.colors;
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        return ValueListenableBuilder<DrivePose?>(
          valueListenable: config.pose,
          builder: (BuildContext context, DrivePose? pose, _) {
            final List<GeoPoint> route = config.scene.route;
            final List<GeoPoint> shown = route.isNotEmpty
                ? route
                : <GeoPoint>[?pose?.position];
            if (shown.isEmpty || constraints.biggest.isEmpty) {
              return const ReliefMap();
            }
            return StaticMapLayer(
              viewport: MapViewport.fit(
                shown,
                constraints.biggest,
                padding: config.padding + const EdgeInsets.all(32),
              ),
              mapbox: const MapboxStaticMap(accessToken: ''),
              overlays: <MapOverlay>[
                if (route.length >= 2)
                  MapPolyline(
                    points: route,
                    color: colors.route,
                    width: 5,
                    casing: colors.casing,
                  ),
                for (final JamStretch jam in config.scene.jams)
                  if (jam.level != JamLevel.free && jam.points.length >= 2)
                    MapPolyline(
                      points: jam.points,
                      color: switch (jam.level) {
                        JamLevel.severe => colors.severe,
                        JamLevel.heavy => colors.heavy,
                        _ => colors.moderate,
                      },
                      width: 5,
                    ),
                if (pose != null)
                  MapMarker(
                    point: pose.position,
                    color: colors.route,
                    radius: 8,
                    ring: colors.casing,
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _LiveDriveMap extends StatefulWidget {
  const _LiveDriveMap({required this.config});

  final DriveMap config;

  @override
  State<_LiveDriveMap> createState() => _LiveDriveMapState();
}

class _LiveDriveMapState extends State<_LiveDriveMap>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  static const double _overviewPitch = 45;
  static const EdgeInsets _overviewMargin = EdgeInsets.all(28);

  /// How long the camera waits after a drag when the parent keeps following.
  static const Duration _regrab = Duration(seconds: 3);

  /// Seconds between updates of the dimmed part of the route.
  static const double _trimEvery = 0.1;

  final VehicleTracker _tracker = VehicleTracker();
  final DriveCameraRig _rig = DriveCameraRig();
  final GyroLook _look = GyroLook();
  final CallGate _gate = CallGate();
  late final Ticker _ticker = createTicker(_tick);
  late final GyroListener _gyro = GyroListener(_look, onTurned: _wake);

  MapboxMap? _map;
  DriveLayers? _layers;
  StreamSubscription<MapContentGestureContext>? _zooms;
  Timer? _regrabTimer;

  RouteTrack? _track;
  Size _size = Size.zero;
  Duration? _lastTick;
  bool _awake = true;
  bool _visible = true;
  bool _reduceMotion = false;
  bool _dark = false;

  /// Whether the ticker moves the camera; otherwise it is the traveller's.
  bool _driving = true;

  /// The camera on screen, whoever moved it.
  CameraFrame? _camera;

  // What the map was last sent.
  CameraFrame? _sentCamera;
  VehicleFrame? _sentVehicle;
  double? _sentTrim;
  double _sinceTrim = 0;

  // Fingers on the map, and whether they moved it yet.
  final Map<int, Offset> _fingers = <int, Offset>{};
  bool _dragging = false;

  DriveMap get _config => widget.config;

  /// Built once: the map view has no reason to rebuild with every scene.
  late final Widget _mapView = MapWidget(
    onMapCreated: _onMapCreated,
    onStyleLoadedListener: (_) => _onStyleLoaded(),
    onCameraChangeListener: _onCameraChanged,
    gestureRecognizers: <Factory<OneSequenceGestureRecognizer>>{
      Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
    },
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _track = RouteTrack.tryParse(_config.scene.route);
    _tracker.setRoute(_track);
    _rig.setMode(_config.mode);
    _config.pose.addListener(_onPose);
    final DrivePose? pose = _config.pose.value;
    if (pose != null) _tracker.update(pose);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reduceMotion = MediaQuery.disableAnimationsOf(context);
    _dark = Theme.of(context).brightness == Brightness.dark;
    _visible = TickerMode.valuesOf(context).enabled;
    _showContent();
    _syncGyro();
    _wake();
  }

  @override
  void didUpdateWidget(covariant _LiveDriveMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final DriveMap old = oldWidget.config;
    if (old.pose != _config.pose) {
      old.pose.removeListener(_onPose);
      _config.pose.addListener(_onPose);
      _onPose();
    }
    final bool rerouted = !listEquals(old.scene.route, _config.scene.route);
    if (rerouted) {
      _track = RouteTrack.tryParse(_config.scene.route);
      _tracker.setRoute(_track);
      _sentTrim = null;
    }
    _showContent();
    if (old.padding != _config.padding) {
      _rig.layout(_size, _config.padding);
      _placeOrnaments();
    }
    if (old.mode != _config.mode) _rig.setMode(_config.mode);

    if (old.overview != _config.overview ||
        (_config.following && !old.following)) {
      _aim();
    } else if (_config.overview && _driving) {
      if (rerouted ||
          old.mode != _config.mode ||
          old.padding != _config.padding) {
        _aim();
      }
    } else if (!_config.following && !_config.overview) {
      if (old.following) _driving = false;
      if (old.mode != _config.mode && !_driving) _tiltInPlace();
    }
    if (old.gyroscope != _config.gyroscope) _syncGyro();
    _wake();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _awake = switch (state) {
      AppLifecycleState.resumed || AppLifecycleState.inactive => true,
      _ => false,
    };
    _syncGyro();
    if (_awake) {
      _wake();
    } else {
      _ticker.stop();
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _config.pose.removeListener(_onPose);
    _regrabTimer?.cancel();
    unawaited(_zooms?.cancel());
    _map = null;
    _layers?.dispose();
    _gyro.stop();
    _ticker.dispose();
    super.dispose();
  }

  void _onMapCreated(MapboxMap map) {
    if (!mounted) return;
    _map = map;
    _layers = DriveLayers(map)..onApplied = _onApplied;
    _showContent();
    // Double taps zoom without the finger ever moving.
    _zooms = map.gestures.zoom.gestureEvents.listen((_) {
      if (_driving && _fingers.isEmpty) _takeOver();
    });
    unawaited(
      _quietly(() async {
        await map.scaleBar.updateSettings(ScaleBarSettings(enabled: false));
        await map.compass.updateSettings(CompassSettings(enabled: false));
      }),
    );
    _placeOrnaments();
    _wake();
  }

  void _placeOrnaments() {
    final MapboxMap? map = _map;
    if (map == null) return;
    final double left = _config.padding.left + 12;
    final double bottom = _config.padding.bottom + 10;
    unawaited(
      _quietly(() async {
        await map.logo.updateSettings(
          LogoSettings(marginLeft: left, marginBottom: bottom),
        );
        await map.attribution.updateSettings(
          AttributionSettings(marginLeft: left + 88, marginBottom: bottom),
        );
      }),
    );
  }

  /// The view can go away while a call is on its way.
  Future<void> _quietly(Future<void> Function() call) async {
    try {
      await call();
    } on Object catch (error) {
      if (mounted) debugPrint('DriveMap: $error');
    }
  }

  void _onStyleLoaded() {
    if (!mounted) return;
    _layers?.styleLoaded();
  }

  void _onApplied() {
    if (!mounted) return;
    // A camera set before the style loads can be dropped; send it again,
    // along with everything that moves.
    if (_driving) _sentCamera = null;
    _sentVehicle = null;
    _sentTrim = null;
    _wake();
  }

  void _onCameraChanged(CameraChangedEventData event) {
    if (!mounted || _driving) return;
    final CameraState state = event.cameraState;
    _camera = CameraFrame(
      center: MercatorPoint.fromGeo(
        GeoPoint(
          state.center.coordinates.lat.toDouble(),
          state.center.coordinates.lng.toDouble(),
        ),
      ),
      zoom: state.zoom,
      bearing: state.bearing,
      pitch: state.pitch,
      padding: EdgeInsets.fromLTRB(
        math.max(0, state.padding.left),
        math.max(0, state.padding.top),
        math.max(0, state.padding.right),
        math.max(0, state.padding.bottom),
      ),
    );
    _turnSigns();
  }

  void _showContent() => _layers?.show(
    DriveContent(
      scene: _config.scene,
      track: _track,
      colors: _config.colors,
      dark: _dark,
      vehicle: _config.vehicleModel,
    ),
  );

  void _onPose() {
    final DrivePose? pose = _config.pose.value;
    if (pose == null) return;
    final bool first = _tracker.frame == null;
    _tracker.update(pose);
    // Until now there was only the route to look at.
    if (first && _driving && !_config.overview) _aim();
    _wake();
  }

  void _syncGyro() {
    if (_config.gyroscope && _awake && _visible) {
      _gyro.start();
    } else {
      _gyro.stop();
    }
  }

  void _onSize(Size size) {
    if (size == _size) return;
    final bool resized = !_size.isEmpty;
    _size = size;
    _rig.layout(size, _config.padding);
    if (!resized || (_driving && _framesRoute)) _aim();
    _wake();
  }

  /// Whether there is only the route to show: on purpose, or for want of a
  /// first fix.
  bool get _framesRoute =>
      _config.scene.route.isNotEmpty &&
      (_config.overview || _tracker.frame == null);

  /// Takes the camera back and glides to what it should look at.
  void _aim() {
    _regrabTimer?.cancel();
    if (_size.isEmpty) return;
    // Not following, the camera stays where it is, once it is somewhere.
    if (!_config.overview && !_config.following && _camera != null) {
      _driving = false;
      return;
    }
    final CameraFrame? camera = _camera;
    if (camera != null && !_driving) _adopt(camera);
    _driving = true;
    if (_framesRoute) {
      _rig.hold(
        RouteFraming.fit(
          _config.scene.route,
          size: _size,
          padding: _config.padding + _overviewMargin,
          pitch: _config.mode == DriveCameraMode.horizon ? _overviewPitch : 0,
        ),
      );
    } else {
      _rig.chase();
    }
  }

  /// Changes the tilt around whatever the traveller is looking at.
  void _tiltInPlace() {
    final CameraFrame? camera = _camera;
    if (camera == null || _dragging) return;
    _adopt(camera);
    _driving = true;
    _rig.hold(camera.copyWith(pitch: _rig.pitchOf(_config.mode)));
  }

  void _adopt(CameraFrame camera) {
    _rig.adopt(camera, yaw: _look.yaw, pitch: _look.pitch);
    _sentCamera = null;
  }

  void _onPointerDown(PointerDownEvent event) {
    _fingers[event.pointer] = event.localPosition;
    if (_fingers.length > 1) _takeOver();
  }

  void _onPointerMove(PointerMoveEvent event) {
    final Offset? down = _fingers[event.pointer];
    if (down == null || _dragging) return;
    // Let go of the camera before Mapbox starts dragging it.
    if ((event.localPosition - down).distance > kTouchSlop / 2) _takeOver();
  }

  void _onPointerEnd(PointerEvent event) {
    _fingers.remove(event.pointer);
    if (_fingers.isNotEmpty || !_dragging) return;
    _dragging = false;
    _scheduleRegrab();
  }

  /// The traveller moves the map from here on.
  void _takeOver() {
    if (_dragging) return;
    _dragging = _fingers.isNotEmpty;
    _driving = false;
    _regrabTimer?.cancel();
    if (!_dragging) _scheduleRegrab();
    _config.onPanned?.call();
  }

  void _scheduleRegrab() {
    _regrabTimer?.cancel();
    _regrabTimer = Timer(_regrab, () {
      if (!mounted || _config.overview || !_config.following) return;
      _aim();
      _wake();
    });
  }

  void _wake() {
    if (!mounted || !_awake || _map == null || _ticker.isActive) return;
    _lastTick = null;
    unawaited(_ticker.start());
  }

  void _tick(Duration elapsed) {
    final Duration? last = _lastTick;
    _lastTick = elapsed;
    final double dt = last == null
        ? 1 / 60
        : math.min(
            1,
            (elapsed - last).inMicroseconds / Duration.microsecondsPerSecond,
          );

    final bool jumped = _tracker.takeJump();
    final double? before = _tracker.frame?.heading;
    final VehicleFrame? vehicle = _tracker.advance(dt);
    final double turned = jumped || before == null || vehicle == null
        ? 0
        : shortestTurn(before, vehicle.heading);
    _look.advance(dt, vehicleTurn: turned);

    if (_driving) {
      if (jumped && !_framesRoute) _rig.snap();
      _camera =
          _rig.advance(
            dt,
            vehicle: vehicle,
            yaw: _look.yaw,
            pitch: _look.pitch,
            instant: _reduceMotion,
          ) ??
          _camera;
      _turnSigns();
    }
    _sinceTrim += dt;
    final bool sent = _send(vehicle);

    if (_driving &&
        _rig.isSettled &&
        _isCameraSent &&
        !_config.overview &&
        !_config.following) {
      // A tilt in place is over: the camera is the traveller's again.
      _driving = false;
    }
    if (sent &&
        _tracker.isSettled &&
        _look.isSettled &&
        (!_driving || _rig.isSettled || _camera == null)) {
      _ticker.stop();
    }
  }

  /// Sends the vehicle and the camera of this frame together, or neither
  /// while the last ones are still on their way. Returns whether the map has
  /// the latest.
  bool _send(VehicleFrame? vehicle) {
    final MapboxMap? map = _map;
    final DriveLayers? layers = _layers;
    if (map == null || layers == null || !_gate.isOpen) return false;

    final CameraFrame? camera = _driving ? _camera : null;
    final CameraFrame? sentCamera = _sentCamera;
    final bool moveCamera =
        camera != null && (sentCamera == null || !camera.looksLike(sentCamera));
    final bool moveVehicle =
        vehicle != null && layers.isReady && !_sameVehicle(vehicle);
    final double? along = vehicle?.along;
    final double? sentTrim = _sentTrim;
    final bool trim =
        along != null &&
        layers.isReady &&
        (sentTrim == null ||
            ((along - sentTrim).abs() > 1 && _sinceTrim >= _trimEvery));
    if (!moveCamera && !moveVehicle && !trim) return true;

    if (moveCamera) _sentCamera = camera;
    if (moveVehicle) _sentVehicle = vehicle;
    if (trim) {
      _sentTrim = along;
      _sinceTrim = 0;
    }
    _gate.run(
      () => Future.wait(<Future<void>>[
        if (moveVehicle) layers.moveVehicle(vehicle.position, vehicle.heading),
        if (moveCamera) map.setCamera(_options(camera)),
        if (trim) layers.trimRoute(along),
      ]),
      onError: (Object error) {
        if (mounted) debugPrint('DriveMap: a frame was lost: $error');
      },
    );
    return false;
  }

  bool get _isCameraSent {
    final CameraFrame? camera = _camera;
    final CameraFrame? sent = _sentCamera;
    return camera != null && sent != null && camera.looksLike(sent);
  }

  bool _sameVehicle(VehicleFrame vehicle) {
    final VehicleFrame? sent = _sentVehicle;
    return sent != null &&
        sent.position.metersTo(vehicle.position) < 0.005 &&
        shortestTurn(sent.heading, vehicle.heading).abs() < 0.02;
  }

  void _turnSigns() {
    final CameraFrame? camera = _camera;
    if (camera != null) _layers?.turnSigns(camera.bearing, camera.center);
  }

  static CameraOptions _options(CameraFrame frame) {
    final GeoPoint center = frame.center.toGeo();
    return CameraOptions(
      center: Point(coordinates: Position(center.longitude, center.latitude)),
      zoom: frame.zoom,
      bearing: frame.bearing,
      pitch: frame.pitch,
      padding: MbxEdgeInsets(
        top: frame.padding.top,
        left: frame.padding.left,
        bottom: frame.padding.bottom,
        right: frame.padding.right,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        _onSize(constraints.biggest);
        return Listener(
          behavior: HitTestBehavior.translucent,
          onPointerDown: _onPointerDown,
          onPointerMove: _onPointerMove,
          onPointerUp: _onPointerEnd,
          onPointerCancel: _onPointerEnd,
          child: _mapView,
        );
      },
    );
  }
}
