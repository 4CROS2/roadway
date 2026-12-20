import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:roadway/src/features/vehicle/presentation/model/vehicle_silhouette.dart';

/// Builds a binary glTF (.glb) model of a vehicle from its [VehicleSilhouette]
/// and paint color, in metres with y up and the front along +x. The result
/// can be placed on a Mapbox map with a model layer.
///
/// The body is the side profile with the wheel arches cut out, extruded to the
/// body width with a narrower greenhouse. Side windows, windshield and rear
/// glass, lights, tyres and rims are separate PBR materials.
final class VehicleGlbBuilder {
  VehicleGlbBuilder(this.silhouette, this.paint);

  final VehicleSilhouette silhouette;
  final Color paint;

  final Map<_Material, _MeshBuilder> _meshes = <_Material, _MeshBuilder>{};

  _MeshBuilder _mesh(_Material material) =>
      _meshes.putIfAbsent(material, _MeshBuilder.new);

  Uint8List build() {
    _body();
    _sideWindows();
    _lights();
    _wheels();
    return _encode();
  }

  // ------------------------------------------------------------- geometry

  double _halfWidthAt(double y) {
    final VehicleSilhouette s = silhouette;
    final double t = ((y - (s.beltY - 0.03)) / (s.height - (s.beltY - 0.03)))
        .clamp(0, 1);
    final double smooth = t * t * (3 - 2 * t);
    return s.halfWidth - smooth * s.greenhouseTaper;
  }

  /// The side outline with arches notched into the bottom edge, CCW.
  List<Offset> _outline() {
    final VehicleSilhouette s = silhouette;
    final List<Offset> p = s.profile;
    final double bottom = p[0].dy;
    final double radius = s.wheelRadius + 0.08;
    final double centerY = s.wheelRadius + 0.02;
    final List<Offset> outline = <Offset>[p[0]];
    for (final double axle in <double>[-s.axleX, s.axleX]) {
      outline.add(Offset(axle - radius, bottom));
      const int steps = 10;
      for (int i = 0; i <= steps; i++) {
        final double a = math.pi - math.pi * i / steps;
        outline.add(
          Offset(axle + radius * math.cos(a), centerY + radius * math.sin(a)),
        );
      }
      outline.add(Offset(axle + radius, bottom));
    }
    outline.addAll(p.skip(1));
    return outline;
  }

  void _body() {
    final List<Offset> outline = _outline();
    final int n = outline.length;
    // Profile edges p5→p6 and p8→p9 are the windshield and rear glass; the
    // outline adds 24 arch points after p0, so shift those indices.
    const int archPoints = 2 * (11 + 2);
    final int windshield = 5 + archPoints;
    final int rearGlass = 8 + archPoints;

    for (int i = 0; i < n; i++) {
      final Offset a = outline[i];
      final Offset b = outline[(i + 1) % n];
      final bool underside = i <= archPoints;
      final _Material material = i == windshield || i == rearGlass
          ? _Material.glass
          : underside
          ? _Material.trim
          : _Material.paint;
      final double wa = _halfWidthAt(a.dy);
      final double wb = _halfWidthAt(b.dy);
      _mesh(material).quad(
        (a.dx, a.dy, wa),
        (b.dx, b.dy, wb),
        (b.dx, b.dy, -wb),
        (a.dx, a.dy, -wa),
      );
    }

    final List<int> triangles = _triangulate(outline);
    final _MeshBuilder paint = _mesh(_Material.paint);
    for (int t = 0; t < triangles.length; t += 3) {
      final Offset a = outline[triangles[t]];
      final Offset b = outline[triangles[t + 1]];
      final Offset c = outline[triangles[t + 2]];
      paint.triangle(
        (a.dx, a.dy, _halfWidthAt(a.dy)),
        (b.dx, b.dy, _halfWidthAt(b.dy)),
        (c.dx, c.dy, _halfWidthAt(c.dy)),
      );
      paint.triangle(
        (a.dx, a.dy, -_halfWidthAt(a.dy)),
        (c.dx, c.dy, -_halfWidthAt(c.dy)),
        (b.dx, b.dy, -_halfWidthAt(b.dy)),
      );
    }
  }

  void _sideWindows() {
    final VehicleSilhouette s = silhouette;
    const double pillar = 0.05;
    const double lift = 0.006;
    final List<(double, double)> panes = <(double, double)>[
      (s.rearGlassX, s.bPillarX - pillar),
      (s.bPillarX + pillar, s.frontGlassX),
    ];
    final _MeshBuilder glass = _mesh(_Material.glass);
    for (final (double left, double right) in panes) {
      final List<Offset> pane = _clip(
        s.profile,
        Rect.fromLTRB(left, s.beltY, right, s.glassTopY - 0.04),
      );
      if (pane.length < 3) continue;
      final List<int> triangles = _triangulate(pane);
      for (int t = 0; t < triangles.length; t += 3) {
        final Offset a = pane[triangles[t]];
        final Offset b = pane[triangles[t + 1]];
        final Offset c = pane[triangles[t + 2]];
        glass.triangle(
          (a.dx, a.dy, _halfWidthAt(a.dy) + lift),
          (b.dx, b.dy, _halfWidthAt(b.dy) + lift),
          (c.dx, c.dy, _halfWidthAt(c.dy) + lift),
        );
        glass.triangle(
          (a.dx, a.dy, -_halfWidthAt(a.dy) - lift),
          (c.dx, c.dy, -_halfWidthAt(c.dy) - lift),
          (b.dx, b.dy, -_halfWidthAt(b.dy) - lift),
        );
      }
    }
  }

  void _lights() {
    final VehicleSilhouette s = silhouette;
    for (final double side in <double>[-1, 1]) {
      final double z = side * (s.halfWidth - 0.26);
      _mesh(_Material.headlight).box(
        (s.frontX - 0.03, (s.headlightY.$1 + s.headlightY.$2) / 2, z),
        (0.05, (s.headlightY.$2 - s.headlightY.$1) / 2, 0.2),
      );
      _mesh(_Material.taillight).box(
        (s.rearX + 0.03, (s.tailLightY.$1 + s.tailLightY.$2) / 2, z),
        (0.05, (s.tailLightY.$2 - s.tailLightY.$1) / 2, 0.22),
      );
    }
  }

  void _wheels() {
    final VehicleSilhouette s = silhouette;
    for (final double x in <double>[-s.axleX, s.axleX]) {
      for (final double side in <double>[-1, 1]) {
        final double z = side * s.track;
        _mesh(_Material.tyre).cylinder(
          center: (x, s.wheelRadius, z),
          radius: s.wheelRadius,
          halfWidth: 0.11,
        );
        _mesh(_Material.rim).disc(
          center: (x, s.wheelRadius, z + side * 0.112),
          radius: s.wheelRadius * 0.62,
          outward: side,
        );
      }
    }
  }

  /// Ear-clipping triangulation of a simple counter-clockwise polygon.
  static List<int> _triangulate(List<Offset> polygon) {
    final List<int> remaining = List<int>.generate(
      polygon.length,
      (int i) => i,
    );
    final List<int> result = <int>[];
    double cross(Offset o, Offset a, Offset b) =>
        (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
    bool inside(Offset p, Offset a, Offset b, Offset c) =>
        cross(a, b, p) >= 0 && cross(b, c, p) >= 0 && cross(c, a, p) >= 0;

    int guard = 0;
    while (remaining.length > 3 && guard++ < 10000) {
      bool clipped = false;
      for (int i = 0; i < remaining.length; i++) {
        final int ia = remaining[(i - 1 + remaining.length) % remaining.length];
        final int ib = remaining[i];
        final int ic = remaining[(i + 1) % remaining.length];
        final Offset a = polygon[ia], b = polygon[ib], c = polygon[ic];
        if (cross(a, b, c) <= 1e-9) continue;
        bool ear = true;
        for (final int j in remaining) {
          if (j == ia || j == ib || j == ic) continue;
          if (inside(polygon[j], a, b, c)) {
            ear = false;
            break;
          }
        }
        if (!ear) continue;
        result.addAll(<int>[ia, ib, ic]);
        remaining.removeAt(i);
        clipped = true;
        break;
      }
      if (!clipped) break;
    }
    if (remaining.length == 3) result.addAll(remaining);
    return result;
  }

  /// Sutherland–Hodgman clip of [polygon] to [rect].
  static List<Offset> _clip(List<Offset> polygon, Rect rect) {
    List<Offset> output = polygon;
    final List<(bool Function(Offset), Offset Function(Offset, Offset))> edges =
        <(bool Function(Offset), Offset Function(Offset, Offset))>[
          (
            (Offset p) => p.dx >= rect.left,
            (Offset a, Offset b) => _atX(a, b, rect.left),
          ),
          (
            (Offset p) => p.dx <= rect.right,
            (Offset a, Offset b) => _atX(a, b, rect.right),
          ),
          (
            (Offset p) => p.dy >= rect.top,
            (Offset a, Offset b) => _atY(a, b, rect.top),
          ),
          (
            (Offset p) => p.dy <= rect.bottom,
            (Offset a, Offset b) => _atY(a, b, rect.bottom),
          ),
        ];
    for (final (bool Function(Offset) keep, Offset Function(Offset, Offset) cut)
        in edges) {
      final List<Offset> input = output;
      output = <Offset>[];
      for (int i = 0; i < input.length; i++) {
        final Offset current = input[i];
        final Offset previous = input[(i - 1 + input.length) % input.length];
        if (keep(current)) {
          if (!keep(previous)) output.add(cut(previous, current));
          output.add(current);
        } else if (keep(previous)) {
          output.add(cut(previous, current));
        }
      }
      if (output.isEmpty) break;
    }
    return output;
  }

  static Offset _atX(Offset a, Offset b, double x) {
    final double t = (x - a.dx) / (b.dx - a.dx);
    return Offset(x, a.dy + (b.dy - a.dy) * t);
  }

  static Offset _atY(Offset a, Offset b, double y) {
    final double t = (y - a.dy) / (b.dy - a.dy);
    return Offset(a.dx + (b.dx - a.dx) * t, y);
  }

  // ------------------------------------------------------------- encoding

  Uint8List _encode() {
    final BytesBuilder bin = BytesBuilder();
    final List<Map<String, Object>> bufferViews = <Map<String, Object>>[];
    final List<Map<String, Object>> accessors = <Map<String, Object>>[];
    final List<Map<String, Object>> primitives = <Map<String, Object>>[];
    final List<Map<String, Object>> materials = <Map<String, Object>>[];

    int view(Uint8List bytes, int target) {
      while (bin.length % 4 != 0) {
        bin.addByte(0);
      }
      bufferViews.add(<String, Object>{
        'buffer': 0,
        'byteOffset': bin.length,
        'byteLength': bytes.length,
        'target': target,
      });
      bin.add(bytes);
      return bufferViews.length - 1;
    }

    for (final MapEntry<_Material, _MeshBuilder> entry in _meshes.entries) {
      final _MeshBuilder mesh = entry.value;
      if (mesh.indices.isEmpty) continue;
      final Float32List positions = Float32List.fromList(mesh.positions);
      final Float32List normals = Float32List.fromList(mesh.normals);
      final Uint32List indices = Uint32List.fromList(mesh.indices);

      final List<double> min = <double>[
        double.infinity,
        double.infinity,
        double.infinity,
      ];
      final List<double> max = <double>[
        -double.infinity,
        -double.infinity,
        -double.infinity,
      ];
      for (int i = 0; i < positions.length; i++) {
        min[i % 3] = math.min(min[i % 3], positions[i]);
        max[i % 3] = math.max(max[i % 3], positions[i]);
      }

      final int positionView = view(positions.buffer.asUint8List(), 34962);
      accessors.add(<String, Object>{
        'bufferView': positionView,
        'componentType': 5126,
        'count': positions.length ~/ 3,
        'type': 'VEC3',
        'min': min,
        'max': max,
      });
      final int positionAccessor = accessors.length - 1;

      final int normalView = view(normals.buffer.asUint8List(), 34962);
      accessors.add(<String, Object>{
        'bufferView': normalView,
        'componentType': 5126,
        'count': normals.length ~/ 3,
        'type': 'VEC3',
      });
      final int normalAccessor = accessors.length - 1;

      final int indexView = view(indices.buffer.asUint8List(), 34963);
      accessors.add(<String, Object>{
        'bufferView': indexView,
        'componentType': 5125,
        'count': indices.length,
        'type': 'SCALAR',
      });

      materials.add(entry.key.toJson(paint));
      primitives.add(<String, Object>{
        'attributes': <String, int>{
          'POSITION': positionAccessor,
          'NORMAL': normalAccessor,
        },
        'indices': accessors.length - 1,
        'material': materials.length - 1,
      });
    }

    while (bin.length % 4 != 0) {
      bin.addByte(0);
    }
    final Uint8List binary = bin.toBytes();
    final Map<String, Object> gltf = <String, Object>{
      'asset': <String, String>{'version': '2.0', 'generator': 'Roadway'},
      'scene': 0,
      'scenes': <Object>[
        <String, Object>{
          'nodes': <int>[0],
        },
      ],
      'nodes': <Object>[
        <String, Object>{'mesh': 0, 'name': 'vehicle'},
      ],
      'meshes': <Object>[
        <String, Object>{'primitives': primitives},
      ],
      'materials': materials,
      'accessors': accessors,
      'bufferViews': bufferViews,
      'buffers': <Object>[
        <String, int>{'byteLength': binary.length},
      ],
    };

    final List<int> jsonBytes = utf8.encode(jsonEncode(gltf));
    final int jsonPadded = (jsonBytes.length + 3) & ~3;
    final int total = 12 + 8 + jsonPadded + 8 + binary.length;
    final ByteData header = ByteData(12 + 8)
      ..setUint32(0, 0x46546C67, Endian.little) // 'glTF'
      ..setUint32(4, 2, Endian.little)
      ..setUint32(8, total, Endian.little)
      ..setUint32(12, jsonPadded, Endian.little)
      ..setUint32(16, 0x4E4F534A, Endian.little); // 'JSON'
    final ByteData binHeader = ByteData(8)
      ..setUint32(0, binary.length, Endian.little)
      ..setUint32(4, 0x004E4942, Endian.little); // 'BIN'

    return (BytesBuilder()
          ..add(header.buffer.asUint8List())
          ..add(jsonBytes)
          ..add(List<int>.filled(jsonPadded - jsonBytes.length, 0x20))
          ..add(binHeader.buffer.asUint8List())
          ..add(binary))
        .toBytes();
  }
}

enum _Material {
  paint,
  glass,
  trim,
  tyre,
  rim,
  headlight,
  taillight;

  Map<String, Object> toJson(Color paintColor) {
    List<double> linear(Color c) => <double>[
      math.pow(c.r, 2.2).toDouble(),
      math.pow(c.g, 2.2).toDouble(),
      math.pow(c.b, 2.2).toDouble(),
      1,
    ];
    final (
      List<double> base,
      double metallic,
      double roughness,
      List<double>? emissive,
    ) = switch (this) {
      _Material.paint => (linear(paintColor), 0.55, 0.32, null),
      glass => (<double>[0.03, 0.04, 0.05, 1], 0.3, 0.08, null),
      trim => (<double>[0.03, 0.03, 0.035, 1], 0.0, 0.75, null),
      tyre => (<double>[0.015, 0.015, 0.015, 1], 0.0, 0.95, null),
      rim => (<double>[0.55, 0.57, 0.6, 1], 0.9, 0.3, null),
      headlight => (<double>[1, 1, 1, 1], 0.0, 0.2, <double>[1, 1, 0.95]),
      taillight => (
        <double>[0.6, 0.02, 0.02, 1],
        0.0,
        0.3,
        <double>[0.8, 0.02, 0.02],
      ),
    };
    return <String, Object>{
      'name': name,
      'doubleSided': true,
      'pbrMetallicRoughness': <String, Object>{
        'baseColorFactor': base,
        'metallicFactor': metallic,
        'roughnessFactor': roughness,
      },
      'emissiveFactor': ?emissive,
    };
  }
}

/// A point or vector in model space.
typedef _V = (double, double, double);

_V _sub(_V a, _V b) => (a.$1 - b.$1, a.$2 - b.$2, a.$3 - b.$3);
_V _cross(_V a, _V b) => (
  a.$2 * b.$3 - a.$3 * b.$2,
  a.$3 * b.$1 - a.$1 * b.$3,
  a.$1 * b.$2 - a.$2 * b.$1,
);
_V _normalize(_V v) {
  final double l = math.sqrt(v.$1 * v.$1 + v.$2 * v.$2 + v.$3 * v.$3);
  return l == 0 ? (0, 1, 0) : (v.$1 / l, v.$2 / l, v.$3 / l);
}

/// Flat-shaded triangles for one material.
final class _MeshBuilder {
  final List<double> positions = <double>[];
  final List<double> normals = <double>[];
  final List<int> indices = <int>[];

  void triangle(_V a, _V b, _V c) {
    final _V n = _normalize(_cross(_sub(b, a), _sub(c, a)));
    final int base = positions.length ~/ 3;
    for (final _V v in <_V>[a, b, c]) {
      positions.addAll(<double>[v.$1, v.$2, v.$3]);
      normals.addAll(<double>[n.$1, n.$2, n.$3]);
    }
    indices.addAll(<int>[base, base + 1, base + 2]);
  }

  /// Quad a-b-c-d, wound so its normal faces away from the car's middle.
  void quad(_V a, _V b, _V c, _V d) {
    triangle(a, c, b);
    triangle(a, d, c);
  }

  void box(_V center, _V half) {
    final (double cx, double cy, double cz) = center;
    final (double hx, double hy, double hz) = half;
    _V p(double sx, double sy, double sz) =>
        (cx + sx * hx, cy + sy * hy, cz + sz * hz);
    // +x, -x, +y, -y, +z, -z faces.
    quad(p(1, -1, 1), p(1, 1, 1), p(1, 1, -1), p(1, -1, -1));
    quad(p(-1, -1, -1), p(-1, 1, -1), p(-1, 1, 1), p(-1, -1, 1));
    quad(p(-1, 1, 1), p(-1, 1, -1), p(1, 1, -1), p(1, 1, 1));
    quad(p(-1, -1, -1), p(-1, -1, 1), p(1, -1, 1), p(1, -1, -1));
    quad(p(-1, -1, 1), p(-1, 1, 1), p(1, 1, 1), p(1, -1, 1));
    quad(p(1, -1, -1), p(1, 1, -1), p(-1, 1, -1), p(-1, -1, -1));
  }

  /// A cylinder along z with flat caps.
  void cylinder({
    required _V center,
    required double radius,
    required double halfWidth,
    int segments = 20,
  }) {
    final (double cx, double cy, double cz) = center;
    for (int i = 0; i < segments; i++) {
      final double a0 = 2 * math.pi * i / segments;
      final double a1 = 2 * math.pi * (i + 1) / segments;
      final _V o0 = (
        cx + radius * math.cos(a0),
        cy + radius * math.sin(a0),
        cz + halfWidth,
      );
      final _V o1 = (
        cx + radius * math.cos(a1),
        cy + radius * math.sin(a1),
        cz + halfWidth,
      );
      final _V i0 = (o0.$1, o0.$2, cz - halfWidth);
      final _V i1 = (o1.$1, o1.$2, cz - halfWidth);
      triangle(o0, i1, o1);
      triangle(o0, i0, i1);
      triangle((cx, cy, cz + halfWidth), o0, o1);
      triangle((cx, cy, cz - halfWidth), i1, i0);
    }
  }

  /// A flat disc facing +z ([outward] 1) or -z (-1).
  void disc({
    required _V center,
    required double radius,
    required double outward,
    int segments = 20,
  }) {
    final (double cx, double cy, double cz) = center;
    for (int i = 0; i < segments; i++) {
      final double a0 = 2 * math.pi * i / segments;
      final double a1 = 2 * math.pi * (i + 1) / segments;
      final _V p0 = (
        cx + radius * math.cos(a0),
        cy + radius * math.sin(a0),
        cz,
      );
      final _V p1 = (
        cx + radius * math.cos(a1),
        cy + radius * math.sin(a1),
        cz,
      );
      if (outward > 0) {
        triangle(center, p0, p1);
      } else {
        triangle(center, p1, p0);
      }
    }
  }
}
