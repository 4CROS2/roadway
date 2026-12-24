import 'dart:async';
import 'dart:math' as math;

import 'package:mapbox_maps_flutter/mapbox_maps_flutter.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';

/// An interactive map of places: a dot per place in the category's color
/// (bigger, ringed, for the one in focus), a dot for the searched point, and
/// a report when the traveller moves the map by hand.
class PlacesMap extends StatefulWidget {
  const PlacesMap({
    super.key,
    required this.center,
    required this.radius,
    required this.places,
    required this.color,
    required this.centerColor,
    required this.onPlaceTap,
    required this.onMoved,
    this.selectedId,
    this.bottomInset = 0,
  });

  /// The searched point; the camera frames [radius] around it.
  final GeoPoint center;
  final int radius;
  final List<Place> places;
  final String? selectedId;
  final Color color;
  final Color centerColor;
  final ValueChanged<String> onPlaceTap;

  /// Where the map rests after the traveller panned or zoomed it.
  final ValueChanged<GeoPoint> onMoved;

  /// Height covered at the bottom (the list sheet), kept out of framing.
  final double bottomInset;

  @override
  State<PlacesMap> createState() => _PlacesMapState();
}

class _PlacesMapState extends State<PlacesMap> {
  MapboxMap? _map;
  CircleAnnotationManager? _markers;
  Cancelable? _taps;
  final List<StreamSubscription<Object?>> _gestures =
      <StreamSubscription<Object?>>[];

  /// Annotation id to place id, for taps.
  Map<String, String> _placeByMarker = <String, String>{};

  /// Set while the traveller drags or pinches; the next idle reports where
  /// the map rests.
  bool _movedByHand = false;

  /// Drawing is chained so markers of an older list never land last.
  Future<void> _drawing = Future<void>.value();
  double _width = 390;

  Future<void> _onMapCreated(MapboxMap map) async {
    _map = map;
    await Future.wait(<Future<void>>[
      map.gestures.updateSettings(
        GesturesSettings(rotateEnabled: false, pitchEnabled: false),
      ),
      map.scaleBar.updateSettings(ScaleBarSettings(enabled: false)),
      map.compass.updateSettings(CompassSettings(enabled: false)),
      map.logo.updateSettings(
        LogoSettings(marginLeft: 12, marginBottom: widget.bottomInset + 8),
      ),
      map.attribution.updateSettings(
        AttributionSettings(
          marginLeft: 100,
          marginBottom: widget.bottomInset + 8,
        ),
      ),
    ]);
    await map.setCamera(_camera());
    _gestures
      ..add(map.gestures.pan.gestureEvents.listen((_) => _movedByHand = true))
      ..add(map.gestures.zoom.gestureEvents.listen((_) => _movedByHand = true));
    final CircleAnnotationManager markers = await map.annotations
        .createCircleAnnotationManager();
    _markers = markers;
    _taps = markers.tapEvents(
      onTap: (CircleAnnotation marker) {
        final String? id = _placeByMarker[marker.id];
        if (id != null) widget.onPlaceTap(id);
      },
    );
    _redraw();
  }

  Future<void> _onStyleLoaded(StyleLoadedEventData _) async {
    final MapboxMap? map = _map;
    if (map == null || !mounted) return;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    try {
      await map.setStyleImportConfigProperty(
        'basemap',
        'lightPreset',
        dark ? 'night' : 'day',
      );
    } on Object catch (error) {
      debugPrint('PlacesMap: could not set the light preset: $error');
    }
    // A camera set before the style loads can be dropped.
    await map.setCamera(_camera());
  }

  Future<void> _onIdle(MapIdleEventData _) async {
    final MapboxMap? map = _map;
    if (map == null || !_movedByHand) return;
    _movedByHand = false;
    final CameraState camera = await map.getCameraState();
    if (!mounted) return;
    final Position at = camera.center.coordinates;
    widget.onMoved(GeoPoint(at.lat.toDouble(), at.lng.toDouble()));
  }

  @override
  void didUpdateWidget(covariant PlacesMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    final MapboxMap? map = _map;
    if (map == null) return;
    if (oldWidget.places != widget.places ||
        oldWidget.selectedId != widget.selectedId ||
        oldWidget.color != widget.color ||
        oldWidget.center != widget.center) {
      _redraw();
    }
    if (oldWidget.center != widget.center ||
        oldWidget.radius != widget.radius) {
      map.easeTo(_camera(), MapAnimationOptions(duration: 900));
    } else if (widget.selectedId != null &&
        widget.selectedId != oldWidget.selectedId) {
      _focusSelected(map);
    }
  }

  /// Brings the place in focus into view, keeping the zoom.
  Future<void> _focusSelected(MapboxMap map) async {
    final Place? place = widget.places
        .where((Place p) => p.id == widget.selectedId)
        .firstOrNull;
    if (place == null) return;
    await map.easeTo(
      CameraOptions(center: _point(place.point), padding: _padding()),
      MapAnimationOptions(duration: 600),
    );
  }

  void _redraw() {
    _drawing = _drawing.then((_) => _draw()).catchError((Object error) {
      debugPrint('PlacesMap: could not draw markers: $error');
    });
  }

  Future<void> _draw() async {
    final CircleAnnotationManager? markers = _markers;
    if (markers == null || !mounted) return;
    final List<Place> places = widget.places;
    final String? selected = widget.selectedId;
    final int color = widget.color.toARGB32();
    final int ring = Colors.white.toARGB32();
    await markers.deleteAll();
    final List<CircleAnnotation?> created = await markers.createMulti(
      <CircleAnnotationOptions>[
        CircleAnnotationOptions(
          geometry: _point(widget.center),
          circleColor: widget.centerColor.toARGB32(),
          circleRadius: 7,
          circleStrokeColor: ring,
          circleStrokeWidth: 3,
          circleSortKey: 0,
        ),
        for (final Place place in places)
          CircleAnnotationOptions(
            geometry: _point(place.point),
            circleColor: color,
            circleRadius: place.id == selected ? 11 : 7.5,
            circleStrokeColor: ring,
            circleStrokeWidth: place.id == selected ? 3.5 : 2,
            circleSortKey: place.id == selected ? 2 : 1,
          ),
      ],
    );
    final Map<String, String> byMarker = <String, String>{};
    for (int i = 0; i < places.length && i + 1 < created.length; i++) {
      final CircleAnnotation? marker = created[i + 1];
      if (marker != null) byMarker[marker.id] = places[i].id;
    }
    _placeByMarker = byMarker;
  }

  CameraOptions _camera() => CameraOptions(
    center: _point(widget.center),
    zoom: _zoomFor(widget.radius),
    bearing: 0,
    pitch: 0,
    padding: _padding(),
  );

  MbxEdgeInsets _padding() =>
      MbxEdgeInsets(top: 72, left: 0, bottom: widget.bottomInset, right: 0);

  /// The zoom at which [radius] metres either side of the center fill the
  /// map's width, with a margin.
  double _zoomFor(int radius) {
    final double latitude = widget.center.latitude * math.pi / 180;
    final double metresPerPixel = (radius * 2.3) / math.max(_width, 200);
    final double zoom =
        math.log(78271.517 * math.cos(latitude) / metresPerPixel) / math.ln2;
    return zoom.clamp(3, 17);
  }

  static Point _point(GeoPoint point) =>
      Point(coordinates: Position(point.longitude, point.latitude));

  @override
  void dispose() {
    _taps?.cancel();
    for (final StreamSubscription<Object?> subscription in _gestures) {
      subscription.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        _width = constraints.maxWidth;
        return MapWidget(
          styleUri: MapboxStyles.STANDARD,
          onMapCreated: _onMapCreated,
          onStyleLoadedListener: _onStyleLoaded,
          onMapIdleListener: _onIdle,
        );
      },
    );
  }
}
