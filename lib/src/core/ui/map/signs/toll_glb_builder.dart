import 'dart:math' as math;
import 'dart:typed_data';

import 'package:roadway/src/core/ui/map/signs/glb_writer.dart';

/// Builds the toll plaza: three lanes between four islands under one canopy,
/// with booths, barriers, lane lights and bollards.
///
/// Metres, y up, the ground at y 0. Traffic runs along +x, so its right hand
/// is +z, and the middle lane is centred on the origin: a route placed on the
/// model drives through it, under the one raised barrier.
final class TollGlbBuilder {
  static const double laneWidth = 3.6;
  static const double islandWidth = 1.8;

  /// Highest point of the canopy.
  static const double roofHeight = 6.95;

  static const double _pitch = laneWidth + islandWidth;
  static const double _islandHalfLength = 7;
  static const double _curb = 0.22;
  static const double _canopyHalfLength = 4.6;
  static const double _canopyHalfWidth = 9.6;
  static const double _canopyBottom = 5.35;
  static const double _canopyEdge = 6.25;

  static const GlbMaterial _concrete = GlbMaterial(
    'concrete',
    color: 0xB9BBB8,
    roughness: 0.95,
  );
  static const GlbMaterial _roof = GlbMaterial(
    'roof',
    color: 0xEEF1F3,
    metallic: 0.1,
    roughness: 0.45,
  );
  static const GlbMaterial _brand = GlbMaterial(
    'fascia',
    color: 0x0E5A8A,
    metallic: 0.1,
    roughness: 0.4,
  );
  static const GlbMaterial _white = GlbMaterial(
    'white',
    color: 0xF6F7F7,
    roughness: 0.5,
  );
  static const GlbMaterial _steel = GlbMaterial(
    'steel',
    color: 0x9AA3AB,
    metallic: 0.8,
    roughness: 0.35,
  );
  static const GlbMaterial _glass = GlbMaterial(
    'glass',
    color: 0x2C4A5A,
    metallic: 0.2,
    roughness: 0.06,
    emissive: 0x1C2A30,
  );
  static const GlbMaterial _dark = GlbMaterial(
    'dark',
    color: 0x24282C,
    roughness: 0.7,
  );
  static const GlbMaterial _yellow = GlbMaterial(
    'yellow',
    color: 0xF7B500,
    roughness: 0.5,
  );
  static const GlbMaterial _red = GlbMaterial(
    'red',
    color: 0xD0201C,
    roughness: 0.45,
  );
  static const GlbMaterial _lamp = GlbMaterial(
    'lamp',
    color: 0xFFFFFF,
    emissive: 0xFFF4DC,
  );
  static const GlbMaterial _go = GlbMaterial(
    'go',
    color: 0x18C45A,
    emissive: 0x18C45A,
  );

  final GlbWriter _writer = GlbWriter('toll');

  int get triangleCount => _writer.triangleCount;

  Uint8List build() {
    _canopy();
    for (int island = 0; island < 4; island++) {
      _island((island - 1.5) * _pitch);
    }
    for (int lane = -1; lane <= 1; lane++) {
      final double z = lane * _pitch;
      final double island = z - _pitch / 2;
      _booth(island);
      _barrier(island, raised: lane == 0);
      _laneLight(z);
    }
    return _writer.encode();
  }

  // --------------------------------------------------------------- canopy

  /// The canopy's section, flat below and arched above, raised [lift] metres.
  static List<(double, double)> _section(double lift) {
    const int steps = 10;
    const double rise = roofHeight - _ribLift - _canopyEdge;
    return <(double, double)>[
      (-_canopyHalfLength, _canopyBottom + 0.1 + lift),
      (_canopyHalfLength, _canopyBottom + 0.1 + lift),
      for (int i = 0; i <= steps; i++)
        (
          _canopyHalfLength * (1 - 2 * i / steps),
          _canopyEdge + rise * math.sin(math.pi * i / steps) + lift,
        ),
    ];
  }

  static const double _ribLift = 0.06;

  void _canopy() {
    _writer.extrudeZ(_roof, _section(0), -_canopyHalfWidth, _canopyHalfWidth);
    const int ribs = 9;
    for (int i = 0; i < ribs; i++) {
      final double z = (i / (ribs - 1) * 2 - 1) * (_canopyHalfWidth - 0.1);
      _writer.extrudeZ(_steel, _section(_ribLift), z - 0.05, z + 0.05);
    }

    // Fascia all around, a little taller than the roof's edge.
    const double middle = (_canopyBottom + _canopyEdge + 0.12) / 2;
    const double half = (_canopyEdge + 0.12 - _canopyBottom) / 2;
    for (final double side in const <double>[-1, 1]) {
      _writer
        ..box(
          _brand,
          (side * (_canopyHalfLength + 0.06), middle, 0),
          (0.08, half, _canopyHalfWidth + 0.14),
        )
        ..box(
          _brand,
          (0, middle, side * (_canopyHalfWidth + 0.06)),
          (_canopyHalfLength, half, 0.08),
        )
        ..box(
          _white,
          (side * (_canopyHalfLength + 0.15), _canopyBottom + 0.08, 0),
          (0.02, 0.05, _canopyHalfWidth + 0.14),
        );
      _name(side);
    }

    for (int lane = -1; lane <= 1; lane++) {
      for (final double x in const <double>[-2.6, 0, 2.6]) {
        _writer.box(
          _lamp,
          (x, _canopyBottom + 0.08, lane * _pitch),
          (0.7, 0.04, 0.16),
        );
      }
    }
  }

  /// PEAJE on the fascia facing [side] along x, as a five by seven bitmap.
  void _name(double side) {
    const List<String> rows = <String>[
      '####..#####..###...#####.#####',
      '#...#.#.....#...#.....#..#....',
      '#...#.#.....#...#.....#..#....',
      '####..####..#####.....#..####.',
      '#.....#.....#...#.....#..#....',
      '#.....#.....#...#.#...#..#....',
      '#.....#####.#...#..###...#####',
    ];
    const double cell = 0.095;
    final double width = rows.first.length * cell;
    const double top = (_canopyBottom + 0.2 + _canopyEdge + 0.12) / 2;
    for (final (int row, String line) in rows.indexed) {
      for (final RegExpMatch run in RegExp('#+').allMatches(line)) {
        // Read from outside, so the text runs the other way on the far side.
        final double from = (run.start * cell - width / 2) * -side;
        final double to = (run.end * cell - width / 2) * -side;
        final double y = top + (3 - row) * cell;
        final double x = side * (_canopyHalfLength + 0.16);
        _writer.face(
          _white,
          <Vec3>[
            (x, y - cell / 2, from),
            (x, y - cell / 2, to),
            (x, y + cell / 2, to),
            (x, y + cell / 2, from),
          ],
          behind: (0, y, 0),
        );
      }
    }
  }

  /// A green arrow over the lane, for arriving traffic.
  void _laneLight(double z) {
    const double y = _canopyBottom - 0.4;
    const double x = -_canopyHalfLength + 0.1;
    const double front = x - 0.11;
    _writer
      ..box(_dark, (x, y, z), (0.1, 0.42, 0.42))
      ..box(_steel, (x, y + 0.48, z), (0.04, 0.1, 0.04))
      ..face(
        _go,
        <Vec3>[
          (front, y - 0.3, z),
          (front, y + 0.02, z - 0.28),
          (front, y + 0.02, z + 0.28),
        ],
        behind: (x, y, z),
      )
      ..face(
        _go,
        <Vec3>[
          (front, y + 0.02, z - 0.1),
          (front, y + 0.02, z + 0.1),
          (front, y + 0.3, z + 0.1),
          (front, y + 0.3, z - 0.1),
        ],
        behind: (x, y, z),
      );
  }

  // -------------------------------------------------------------- islands

  void _island(double z) {
    _writer
      ..extrudeY(_yellow, _stadium(z, 0), 0, _curb * 0.8)
      ..extrudeY(_concrete, _stadium(z, 0.08), 0, _curb);

    for (final double x in const <double>[-3.5, 3.5]) {
      _writer
        ..cylinder(
          _steel,
          (x, _curb, z),
          (x, _canopyBottom + 0.12, z),
          radius: 0.17,
          segments: 14,
        )
        ..box(_concrete, (x, _curb + 0.2, z), (0.32, 0.2, 0.32))
        // Struts spreading the canopy's load.
        ..beam(
          _steel,
          (x, _canopyBottom - 0.7, z),
          (x, _canopyBottom + 0.12, z - 0.8),
          halfHeight: 0.05,
          halfWidth: 0.05,
        )
        ..beam(
          _steel,
          (x, _canopyBottom - 0.7, z),
          (x, _canopyBottom + 0.12, z + 0.8),
          halfHeight: 0.05,
          halfWidth: 0.05,
        );
    }

    // A striped drum takes the hit first, then the bollards.
    for (int band = 0; band < 5; band++) {
      _writer.cylinder(
        band.isEven ? _yellow : _dark,
        (-6.15, _curb + band * 0.24, z),
        (-6.15, _curb + (band + 1) * 0.24, z),
        radius: 0.42,
        segments: 12,
      );
    }
    for (final double x in const <double>[-5.1, 5.1, 6.1]) {
      for (final double side in const <double>[-0.6, 0.6]) {
        _writer
          ..cylinder(
            _yellow,
            (x, _curb, z + side),
            (x, _curb + 0.95, z + side),
            radius: 0.09,
            segments: 8,
          )
          ..cylinder(
            _dark,
            (x, _curb + 0.62, z + side),
            (x, _curb + 0.78, z + side),
            radius: 0.095,
            segments: 8,
          );
      }
    }
  }

  /// An island's outline with round ends, [inset] metres in from the curb.
  static List<(double, double)> _stadium(double z, double inset) {
    const int steps = 8;
    const double radius = islandWidth / 2;
    const double straight = _islandHalfLength - radius;
    return <(double, double)>[
      for (final int end in const <int>[1, -1])
        for (int i = 0; i <= steps; i++)
          (
            end *
                (straight +
                    (radius - inset) *
                        math.cos(math.pi * i / steps - math.pi / 2)),
            z +
                end *
                    (radius - inset) *
                    math.sin(math.pi * i / steps - math.pi / 2),
          ),
    ];
  }

  // --------------------------------------------------------------- booths

  void _booth(double z) {
    const double halfLength = 1.35;
    const double halfWidth = 0.66;
    const double sill = 1.25;
    const double head = 2.45;
    const double middle = (sill + head) / 2;
    const double halfGlass = (head - sill) / 2;

    _writer
      ..box(
        _white,
        (0, (_curb + sill) / 2, z),
        (halfLength, (sill - _curb) / 2, halfWidth),
      )
      ..box(_brand, (0, 0.85, z), (halfLength + 0.012, 0.13, halfWidth + 0.012))
      ..box(
        _glass,
        (0, middle, z),
        (halfLength - 0.04, halfGlass, halfWidth - 0.04),
      )
      ..box(_dark, (0, sill, z + halfWidth + 0.1), (0.45, 0.03, 0.14))
      ..box(
        _white,
        (0, head + 0.1, z),
        (halfLength + 0.18, 0.1, halfWidth + 0.16),
      )
      ..box(_steel, (-0.5, head + 0.34, z), (0.42, 0.14, 0.32));

    // Window frames.
    for (final double x in const <double>[
      -halfLength + 0.05,
      -0.45,
      0.45,
      halfLength - 0.05,
    ]) {
      for (final double side in const <double>[-1, 1]) {
        _writer.box(
          _steel,
          (x, middle, z + side * (halfWidth - 0.04)),
          (0.04, halfGlass, 0.035),
        );
      }
    }
  }

  // ------------------------------------------------------------- barriers

  /// A barrier on the island at [z], closing the lane on its +z side.
  void _barrier(double z, {required bool raised}) {
    const double x = 2.35;
    const double y = 1.05;
    const int bands = 7;
    const double length = 3.7;
    final double pivot = z + 0.45;
    final double angle = raised ? 80 * math.pi / 180 : 0;

    Vec3 along(double distance) => (
      x - 0.24,
      y + distance * math.sin(angle),
      pivot + distance * math.cos(angle),
    );

    _writer
      ..box(
        _yellow,
        (x, (_curb + 1.2) / 2, pivot),
        (0.19, (1.2 - _curb) / 2, 0.19),
      )
      ..box(_dark, (x, 1.23, pivot), (0.21, 0.03, 0.21))
      ..cylinder(
        _dark,
        (x - 0.17, y, pivot),
        (x - 0.32, y, pivot),
        radius: 0.12,
      );
    for (int i = 0; i < bands; i++) {
      _writer.beam(
        i.isEven ? _red : _white,
        along(length * i / bands),
        along(length * (i + 1) / bands),
        halfHeight: 0.06,
        halfWidth: 0.035,
      );
    }
  }
}
