import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/ui/shaders/shader_surface.dart';

/// A rendered picture ready for `MapboxMap.addStyleImage`.
final class MapSprite {
  const MapSprite({
    required this.width,
    required this.height,
    required this.rgba,
    required this.scale,
  });

  /// Pixels.
  final int width;
  final int height;

  /// Premultiplied RGBA, row by row.
  final Uint8List rgba;

  /// Pixels per logical point.
  final double scale;
}

typedef _SpriteKey = (RoadSignKind, int view, bool dark, int? limit, double);

/// Renders the 3D road signs with a fragment shader, off screen.
abstract final class RoadSignSprites {
  /// Views rendered around each sign.
  static const int views = 24;

  /// Logical size of every sprite. The plate is about 58 points across.
  static const ui.Size size = ui.Size(64, 96);

  /// Logical points between the picture's bottom edge and the foot of the
  /// post, room for the contact shadow in front of it.
  static const double footInset = 4;

  static final Map<_SpriteKey, Future<MapSprite>> _cache =
      <_SpriteKey, Future<MapSprite>>{};

  /// The sign seen turned by [view] * 360 / [views] degrees: view 0 faces the
  /// camera; higher views turn it clockwise seen from above. Same arguments,
  /// same (cached) picture. The foot of the post is at the bottom centre.
  ///
  /// [view] wraps around. [speedLimit] (1 to 999) only shows on
  /// [RoadSignKind.speedCamera].
  static Future<MapSprite> render(
    RoadSignKind kind, {
    required int view,
    required bool dark,
    int? speedLimit,
    double scale = 3,
  }) {
    final int? limit =
        kind == RoadSignKind.speedCamera &&
            speedLimit != null &&
            speedLimit > 0 &&
            speedLimit < 1000
        ? speedLimit
        : null;
    final _SpriteKey key = (kind, view % views, dark, limit, scale);
    final Future<MapSprite>? cached = _cache[key];
    if (cached != null) return cached;

    final Future<MapSprite> sprite = _draw(key);
    _cache[key] = sprite;
    // A failure is reported to whoever asked, and the next request retries.
    sprite.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_cache[key], sprite)) _cache.remove(key);
      },
    );
    return sprite;
  }

  static Future<MapSprite> _draw(_SpriteKey key) async {
    final (RoadSignKind kind, int view, bool dark, int? limit, double scale) =
        key;
    final ui.FragmentProgram program = await AppShader.roadSign.load();
    final int width = (size.width * scale).round();
    final int height = (size.height * scale).round();
    final ui.Size pixels = ui.Size(width.toDouble(), height.toDouble());

    final ui.FragmentShader shader = program.fragmentShader();
    final UniformWriter writer = UniformWriter(shader)
      ..size(pixels)
      ..float(view * 2 * math.pi / views)
      ..float(kind.index.toDouble())
      ..float(dark ? 1 : 0);
    _digits(limit).forEach(writer.float);
    writer.float(footInset / size.height);

    final ui.PictureRecorder recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
        .drawRect(ui.Offset.zero & pixels, ui.Paint()..shader = shader);
    final ui.Picture picture = recorder.endRecording();
    try {
      final ui.Image image = await picture.toImage(width, height);
      try {
        final ByteData? data = await image.toByteData();
        if (data == null) {
          throw StateError('The ${kind.key} sign has no pixels');
        }
        return MapSprite(
          width: width,
          height: height,
          rgba: data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
          scale: scale,
        );
      } finally {
        image.dispose();
      }
    } finally {
      picture.dispose();
      shader.dispose();
    }
  }

  /// The limit's digits, left to right, padded to three, then their count.
  static List<double> _digits(int? limit) {
    final String text = limit == null ? '' : '$limit';
    return <double>[
      for (int i = 0; i < 3; i++) i < text.length ? double.parse(text[i]) : 0,
      text.length.toDouble(),
    ];
  }
}
