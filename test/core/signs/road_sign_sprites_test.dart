import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/ui/map/signs/road_sign_sprites.dart';

/// Small enough to raster every kind quickly on the host.
const double _scale = 1;

Future<MapSprite> _render(
  RoadSignKind kind, {
  int view = 0,
  bool dark = false,
  int? speedLimit,
}) => RoadSignSprites.render(
  kind,
  view: view,
  dark: dark,
  speedLimit: speedLimit,
  scale: _scale,
);

int _alpha(MapSprite sprite, int x, int y) =>
    sprite.rgba[4 * (y * sprite.width + x) + 3];

/// Mean difference per channel, 0..255.
double _difference(MapSprite a, MapSprite b) {
  int sum = 0;
  for (int i = 0; i < a.rgba.length; i++) {
    sum += (a.rgba[i] - b.rgba[i]).abs();
  }
  return sum / a.rgba.length;
}

/// Share of opaque pixels with a clear hue: paint, not metal or black.
double _painted(MapSprite sprite) {
  final Uint8List rgba = sprite.rgba;
  int painted = 0;
  int opaque = 0;
  for (int i = 0; i < rgba.length; i += 4) {
    if (rgba[i + 3] < 250) continue;
    opaque++;
    final List<int> rgb = rgba.sublist(i, i + 3)..sort();
    if (rgb.last - rgb.first > 90) painted++;
  }
  return painted / opaque;
}

/// First and last column with an opaque pixel in the plate's rows.
(int, int) _plateColumns(MapSprite sprite) {
  int first = sprite.width;
  int last = -1;
  for (int y = 0; y < sprite.height ~/ 2; y++) {
    for (int x = 0; x < sprite.width; x++) {
      if (_alpha(sprite, x, y) < 250) continue;
      if (x < first) first = x;
      if (x > last) last = x;
    }
  }
  return (first, last);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final RoadSignKind kind in RoadSignKind.values) {
    test('${kind.key} stands whole on a transparent background', () async {
      for (final bool dark in <bool>[false, true]) {
        for (final int view in <int>[0, 3, 6, 12]) {
          final MapSprite sprite = await _render(kind, view: view, dark: dark);
          final int right = sprite.width - 1;
          final int bottom = sprite.height - 1;
          expect(sprite.rgba.length, 4 * sprite.width * sprite.height);
          for (int x = 0; x <= right; x++) {
            expect(_alpha(sprite, x, 0), 0, reason: 'top edge, view $view');
          }
          for (int y = 0; y <= bottom; y++) {
            expect(_alpha(sprite, 0, y), 0, reason: 'left edge, view $view');
            expect(_alpha(sprite, right, y), 0, reason: 'right edge, $view');
          }
          // The post meets the ground at the bottom centre.
          final int foot = bottom - RoadSignSprites.footInset.round() - 2;
          expect(_alpha(sprite, sprite.width ~/ 2, foot), 255);

          for (int i = 0; i < sprite.rgba.length; i += 4) {
            final int alpha = sprite.rgba[i + 3];
            expect(sprite.rgba[i] <= alpha, isTrue, reason: 'premultiplied');
            expect(sprite.rgba[i + 1] <= alpha, isTrue);
            expect(sprite.rgba[i + 2] <= alpha, isTrue);
          }
        }
      }
    });
  }

  test('every kind has its own face', () async {
    final List<MapSprite> fronts = <MapSprite>[
      for (final RoadSignKind kind in RoadSignKind.values) await _render(kind),
    ];
    for (int a = 0; a < fronts.length; a++) {
      for (int b = a + 1; b < fronts.length; b++) {
        expect(
          _difference(fronts[a], fronts[b]),
          greaterThan(3),
          reason: '${RoadSignKind.values[a]} and ${RoadSignKind.values[b]}',
        );
      }
    }
  });

  test('the back is bare metal', () async {
    for (final RoadSignKind kind in RoadSignKind.values) {
      final MapSprite front = await _render(kind);
      final MapSprite back = await _render(kind, view: 12);
      expect(_difference(front, back), greaterThan(8), reason: kind.key);
      expect(_painted(back), 0, reason: kind.key);
      if (kind != RoadSignKind.speedCamera) {
        expect(_painted(front), greaterThan(0.25), reason: kind.key);
      }
    }
  });

  test('turns clockwise seen from above, thin when edge on', () async {
    final MapSprite edge = await _render(RoadSignKind.closure, view: 6);
    final (int first, int last) = _plateColumns(edge);
    expect(last - first, lessThan(16));
    // Facing the viewer's left, the plate hangs on the left of its post.
    expect(edge.width / 2 - first, greaterThan(last - edge.width / 2));

    final (int left, int right) = _plateColumns(
      await _render(RoadSignKind.closure),
    );
    expect(right - left, greaterThan(48));
  });

  test('the camera sign shows its limit, other signs ignore it', () async {
    final MapSprite plain = await _render(RoadSignKind.speedCamera);
    final MapSprite eighty = await _render(
      RoadSignKind.speedCamera,
      speedLimit: 80,
    );
    final MapSprite sixty = await _render(
      RoadSignKind.speedCamera,
      speedLimit: 60,
    );
    expect(_difference(plain, eighty), greaterThan(3));
    expect(_difference(eighty, sixty), greaterThan(0.2));
    expect(
      _render(RoadSignKind.police, speedLimit: 80),
      same(_render(RoadSignKind.police)),
    );
  });

  test('night dims the metal and keeps the face bright', () async {
    double brightness(MapSprite sprite) {
      int sum = 0;
      for (int i = 0; i < sprite.rgba.length; i += 4) {
        if (sprite.rgba[i + 3] == 255) sum += sprite.rgba[i + 1];
      }
      return sum.toDouble();
    }

    final double frontRatio =
        brightness(await _render(RoadSignKind.hazard, dark: true)) /
        brightness(await _render(RoadSignKind.hazard));
    final double backRatio =
        brightness(await _render(RoadSignKind.hazard, view: 12, dark: true)) /
        brightness(await _render(RoadSignKind.hazard, view: 12));
    expect(frontRatio, greaterThan(0.85));
    expect(backRatio, lessThan(0.8));
  });

  test('same arguments share one picture', () async {
    final Future<MapSprite> first = _render(RoadSignKind.hazard, view: 1);
    expect(_render(RoadSignKind.hazard, view: 1), same(first));
    expect(
      _render(RoadSignKind.hazard, view: 1 + RoadSignSprites.views),
      same(first),
    );
    await first;
    expect(_render(RoadSignKind.hazard, view: 1), same(first));
    expect(_render(RoadSignKind.hazard, view: 2), isNot(same(first)));
  });

  test('a failure is not cached', () async {
    Future<MapSprite> broken() => RoadSignSprites.render(
      RoadSignKind.hazard,
      view: 0,
      dark: false,
      scale: 0,
    );
    final Future<MapSprite> first = broken();
    await expectLater(first, throwsA(anything));
    final Future<MapSprite> second = broken();
    expect(second, isNot(same(first)));
    await expectLater(second, throwsA(anything));
  });
}
