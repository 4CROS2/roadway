import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

/// A point or vector in model space, y up.
typedef Vec3 = (double x, double y, double z);

/// A PBR material: an sRGB `0xRRGGBB` color, and optionally light it gives
/// off, in the same form.
final class GlbMaterial {
  const GlbMaterial(
    this.name, {
    required this.color,
    this.metallic = 0,
    this.roughness = 0.8,
    this.emissive,
  });

  final String name;
  final int color;
  final double metallic;
  final double roughness;
  final int? emissive;

  Map<String, Object> _toJson() => <String, Object>{
    'name': name,
    'pbrMetallicRoughness': <String, Object>{
      'baseColorFactor': <double>[..._linear(color), 1],
      'metallicFactor': metallic,
      'roughnessFactor': roughness,
    },
    if (emissive case final int light) 'emissiveFactor': _linear(light),
  };

  static List<double> _linear(int rgb) => <double>[
    for (final int shift in <int>[16, 8, 0])
      math.pow(((rgb >> shift) & 0xFF) / 255, 2.2).toDouble(),
  ];
}

/// Collects convex solids by material and writes them as one binary glTF
/// (.glb) mesh, one primitive per material. Faces are wound and lit outwards.
final class GlbWriter {
  GlbWriter(this.name);

  final String name;

  final Map<GlbMaterial, _Mesh> _meshes = <GlbMaterial, _Mesh>{};

  int get triangleCount => _meshes.values.fold(
    0,
    (int sum, _Mesh mesh) => sum + mesh.indices.length ~/ 3,
  );

  /// A flat convex polygon facing away from [behind].
  void face(GlbMaterial material, List<Vec3> points, {required Vec3 behind}) {
    final Vec3 normal = _normalize(
      _cross(_sub(points[1], points[0]), _sub(points[2], points[0])),
    );
    final bool outwards = _dot(normal, _sub(points[0], behind)) >= 0;
    final Vec3 n = outwards ? normal : _scale(normal, -1);
    _mesh(material).polygon(outwards ? points : points.reversed, (_) => n);
  }

  /// An axis-aligned box.
  void box(GlbMaterial material, Vec3 center, Vec3 half) => beam(
    material,
    (center.$1 - half.$1, center.$2, center.$3),
    (center.$1 + half.$1, center.$2, center.$3),
    halfHeight: half.$2,
    halfWidth: half.$3,
  );

  /// A box running from [a] to [b]. Its height is measured towards y, or
  /// towards x when it stands upright.
  void beam(
    GlbMaterial material,
    Vec3 a,
    Vec3 b, {
    required double halfHeight,
    required double halfWidth,
  }) {
    final (Vec3 height, Vec3 width) = _frame(_sub(b, a));
    final List<Vec3> corners = <Vec3>[
      for (final (double h, double w) in const <(double, double)>[
        (-1, -1),
        (1, -1),
        (1, 1),
        (-1, 1),
      ])
        _add(_scale(height, h * halfHeight), _scale(width, w * halfWidth)),
    ];
    _sweep(material, corners, a, b);
  }

  /// A convex [outline] in the x-y plane, extruded from [z0] to [z1].
  void extrudeZ(
    GlbMaterial material,
    List<(double, double)> outline,
    double z0,
    double z1,
  ) => _sweep(
    material,
    <Vec3>[for (final (double x, double y) in outline) (x, y, 0)],
    (0, 0, z0),
    (0, 0, z1),
  );

  /// A convex [outline] in the x-z plane, extruded from [y0] up to [y1].
  void extrudeY(
    GlbMaterial material,
    List<(double, double)> outline,
    double y0,
    double y1,
  ) => _sweep(
    material,
    <Vec3>[for (final (double x, double z) in outline) (x, 0, z)],
    (0, y0, 0),
    (0, y1, 0),
  );

  /// A round bar from [a] to [b] with smooth sides and flat ends.
  void cylinder(
    GlbMaterial material,
    Vec3 a,
    Vec3 b, {
    required double radius,
    int segments = 12,
  }) {
    final (Vec3 u, Vec3 v) = _frame(_sub(b, a));
    final List<Vec3> directions = <Vec3>[
      for (int i = 0; i < segments; i++)
        _add(
          _scale(u, math.cos(2 * math.pi * i / segments)),
          _scale(v, math.sin(2 * math.pi * i / segments)),
        ),
    ];
    final _Mesh mesh = _mesh(material);
    for (int i = 0; i < segments; i++) {
      final Vec3 n0 = directions[i];
      final Vec3 n1 = directions[(i + 1) % segments];
      final Vec3 r0 = _scale(n0, radius);
      final Vec3 r1 = _scale(n1, radius);
      final List<Vec3> normals = <Vec3>[n0, n0, n1, n1];
      final List<Vec3> side = <Vec3>[
        _add(a, r0),
        _add(b, r0),
        _add(b, r1),
        _add(a, r1),
      ];
      final bool outwards =
          _dot(_cross(_sub(side[1], side[0]), _sub(side[2], side[0])), n0) > 0;
      mesh.polygon(
        outwards ? side : side.reversed,
        (int index) => normals[outwards ? index : 3 - index],
      );
    }
    face(material, <Vec3>[
      for (final Vec3 d in directions) _add(a, _scale(d, radius)),
    ], behind: b);
    face(material, <Vec3>[
      for (final Vec3 d in directions) _add(b, _scale(d, radius)),
    ], behind: a);
  }

  /// The prism between [outline] placed at [a] and at [b].
  void _sweep(GlbMaterial material, List<Vec3> outline, Vec3 a, Vec3 b) {
    final List<Vec3> start = <Vec3>[for (final Vec3 p in outline) _add(a, p)];
    final List<Vec3> end = <Vec3>[for (final Vec3 p in outline) _add(b, p)];
    Vec3 inside = (0, 0, 0);
    for (final Vec3 p in <Vec3>[...start, ...end]) {
      inside = _add(inside, _scale(p, 0.5 / outline.length));
    }
    for (int i = 0; i < outline.length; i++) {
      final int j = (i + 1) % outline.length;
      face(material, <Vec3>[
        start[i],
        start[j],
        end[j],
        end[i],
      ], behind: inside);
    }
    face(material, start, behind: inside);
    face(material, end, behind: inside);
  }

  _Mesh _mesh(GlbMaterial material) => _meshes.putIfAbsent(material, _Mesh.new);

  Uint8List encode() {
    final BytesBuilder bin = BytesBuilder();
    final List<Map<String, Object>> views = <Map<String, Object>>[];
    final List<Map<String, Object>> accessors = <Map<String, Object>>[];
    final List<Map<String, Object>> primitives = <Map<String, Object>>[];

    // Every element is 4 bytes wide, so the views stay aligned.
    int accessor(Uint8List bytes, int target, Map<String, Object> layout) {
      views.add(<String, Object>{
        'buffer': 0,
        'byteOffset': bin.length,
        'byteLength': bytes.length,
        'target': target,
      });
      bin.add(bytes);
      accessors.add(<String, Object>{
        'bufferView': views.length - 1,
        ...layout,
      });
      return accessors.length - 1;
    }

    const int arrayBuffer = 34962;
    const int elementArrayBuffer = 34963;
    const int float32 = 5126;
    const int uint32 = 5125;

    for (final _Mesh mesh in _meshes.values) {
      final Float32List positions = Float32List.fromList(mesh.positions);
      final Float32List normals = Float32List.fromList(mesh.normals);
      final Uint32List indices = Uint32List.fromList(mesh.indices);
      final int count = positions.length ~/ 3;
      double bound(int axis, double Function(double, double) pick) =>
          Iterable<double>.generate(
            count,
            (int i) => positions[3 * i + axis],
          ).reduce(pick);

      primitives.add(<String, Object>{
        'attributes': <String, int>{
          'POSITION': accessor(
            positions.buffer.asUint8List(),
            arrayBuffer,
            <String, Object>{
              'componentType': float32,
              'count': count,
              'type': 'VEC3',
              'min': <double>[for (int i = 0; i < 3; i++) bound(i, math.min)],
              'max': <double>[for (int i = 0; i < 3; i++) bound(i, math.max)],
            },
          ),
          'NORMAL': accessor(
            normals.buffer.asUint8List(),
            arrayBuffer,
            <String, Object>{
              'componentType': float32,
              'count': count,
              'type': 'VEC3',
            },
          ),
        },
        'indices': accessor(
          indices.buffer.asUint8List(),
          elementArrayBuffer,
          <String, Object>{
            'componentType': uint32,
            'count': indices.length,
            'type': 'SCALAR',
          },
        ),
        'material': primitives.length,
      });
    }

    final Uint8List binary = bin.toBytes();
    final List<int> json = utf8.encode(
      jsonEncode(<String, Object>{
        'asset': <String, String>{'version': '2.0', 'generator': 'Roadway'},
        'scene': 0,
        'scenes': <Object>[
          <String, Object>{
            'nodes': <int>[0],
          },
        ],
        'nodes': <Object>[
          <String, Object>{'mesh': 0, 'name': name},
        ],
        'meshes': <Object>[
          <String, Object>{'primitives': primitives},
        ],
        'materials': <Object>[
          for (final GlbMaterial material in _meshes.keys) material._toJson(),
        ],
        'accessors': accessors,
        'bufferViews': views,
        'buffers': <Object>[
          <String, int>{'byteLength': binary.length},
        ],
      }),
    );
    final int jsonLength = (json.length + 3) & ~3;

    Uint8List words(List<int> values) {
      final ByteData data = ByteData(4 * values.length);
      for (final (int i, int value) in values.indexed) {
        data.setUint32(4 * i, value, Endian.little);
      }
      return data.buffer.asUint8List();
    }

    const int magic = 0x46546C67; // 'glTF'
    const int jsonChunk = 0x4E4F534A; // 'JSON'
    const int binaryChunk = 0x004E4942; // 'BIN'
    final int total = 12 + 8 + jsonLength + 8 + binary.length;
    return (BytesBuilder()
          ..add(words(<int>[magic, 2, total, jsonLength, jsonChunk]))
          ..add(json)
          ..add(List<int>.filled(jsonLength - json.length, 0x20))
          ..add(words(<int>[binary.length, binaryChunk]))
          ..add(binary))
        .toBytes();
  }

  /// Two unit vectors across [axis] and each other, the first towards y when
  /// the axis allows it.
  static (Vec3, Vec3) _frame(Vec3 axis) {
    final Vec3 along = _normalize(axis);
    final Vec3 hint = along.$2.abs() > 0.99 ? (1, 0, 0) : (0, 1, 0);
    final Vec3 across = _normalize(_cross(along, hint));
    return (_cross(across, along), across);
  }
}

/// Triangles of one material.
final class _Mesh {
  final List<double> positions = <double>[];
  final List<double> normals = <double>[];
  final List<int> indices = <int>[];

  void polygon(Iterable<Vec3> points, Vec3 Function(int index) normal) {
    final int first = positions.length ~/ 3;
    int count = 0;
    for (final Vec3 p in points) {
      final Vec3 n = normal(count++);
      positions.addAll(<double>[p.$1, p.$2, p.$3]);
      normals.addAll(<double>[n.$1, n.$2, n.$3]);
    }
    for (int i = 1; i < count - 1; i++) {
      indices.addAll(<int>[first, first + i, first + i + 1]);
    }
  }
}

Vec3 _add(Vec3 a, Vec3 b) => (a.$1 + b.$1, a.$2 + b.$2, a.$3 + b.$3);
Vec3 _sub(Vec3 a, Vec3 b) => (a.$1 - b.$1, a.$2 - b.$2, a.$3 - b.$3);
Vec3 _scale(Vec3 v, double s) => (v.$1 * s, v.$2 * s, v.$3 * s);
double _dot(Vec3 a, Vec3 b) => a.$1 * b.$1 + a.$2 * b.$2 + a.$3 * b.$3;
Vec3 _cross(Vec3 a, Vec3 b) => (
  a.$2 * b.$3 - a.$3 * b.$2,
  a.$3 * b.$1 - a.$1 * b.$3,
  a.$1 * b.$2 - a.$2 * b.$1,
);
Vec3 _normalize(Vec3 v) => _scale(v, 1 / math.sqrt(_dot(v, v)));
