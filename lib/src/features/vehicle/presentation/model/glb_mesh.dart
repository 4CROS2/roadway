import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

/// One material's triangles from a binary glTF, flattened to model space.
final class GlbPart {
  const GlbPart({
    required this.material,
    required this.color,
    required this.metallic,
    required this.positions,
  });

  final String material;

  /// Base color in sRGB, alpha included.
  final Color color;
  final double metallic;

  /// Three xyz vertices per triangle, already transformed by the node tree.
  final Float32List positions;

  int get triangleCount => positions.length ~/ 9;
}

/// Reads the geometry and flat material colors of a binary glTF (.glb), and
/// recolors a named material. Textures are ignored: a viewer that shades by
/// face only needs each material's base color.
abstract final class GlbMesh {
  static const int _magic = 0x46546C67;
  static const int _json = 0x4E4F534A;

  /// The model's triangles, grouped by material.
  static List<GlbPart> parse(Uint8List glb) {
    final (Map<String, Object?> json, ByteData bin) = _split(glb);
    final List<Object?> nodes = json['nodes']! as List<Object?>;
    final List<Object?> meshes = json['meshes']! as List<Object?>;
    final List<Object?> materials =
        (json['materials'] as List<Object?>?) ?? const <Object?>[];
    final Map<int, List<double>> byMaterial = <int, List<double>>{};

    void walk(int index, Float64List parent) {
      final Map<String, Object?> node = nodes[index]! as Map<String, Object?>;
      final Float64List world = _multiply(parent, _local(node));
      final int? mesh = node['mesh'] as int?;
      if (mesh != null) {
        final Map<String, Object?> m = meshes[mesh]! as Map<String, Object?>;
        for (final Object? p in m['primitives']! as List<Object?>) {
          final Map<String, Object?> primitive = p! as Map<String, Object?>;
          if ((primitive['mode'] as int? ?? 4) != 4) continue;
          final Map<String, Object?> attributes =
              primitive['attributes']! as Map<String, Object?>;
          final Float32List positions = _floats(
            json,
            bin,
            attributes['POSITION']! as int,
          );
          final List<int> indices = primitive['indices'] == null
              ? List<int>.generate(positions.length ~/ 3, (int i) => i)
              : _ints(json, bin, primitive['indices']! as int);
          final List<double> out = byMaterial.putIfAbsent(
            primitive['material'] as int? ?? -1,
            () => <double>[],
          );
          for (final int i in indices) {
            final double x = positions[i * 3];
            final double y = positions[i * 3 + 1];
            final double z = positions[i * 3 + 2];
            out
              ..add(world[0] * x + world[4] * y + world[8] * z + world[12])
              ..add(world[1] * x + world[5] * y + world[9] * z + world[13])
              ..add(world[2] * x + world[6] * y + world[10] * z + world[14]);
          }
        }
      }
      for (final Object? child
          in (node['children'] as List<Object?>?) ?? const <Object?>[]) {
        walk(child! as int, world);
      }
    }

    final Map<String, Object?> scene =
        (json['scenes']! as List<Object?>)[json['scene'] as int? ?? 0]!
            as Map<String, Object?>;
    for (final Object? root in scene['nodes']! as List<Object?>) {
      walk(root! as int, _identity());
    }

    return <GlbPart>[
      for (final MapEntry<int, List<double>> entry in byMaterial.entries)
        _part(
          entry.key < 0 ? null : materials[entry.key] as Map<String, Object?>?,
          Float32List.fromList(entry.value),
        ),
    ];
  }

  /// A copy of [glb] with the base color of [material] set to [color].
  static Uint8List repaint(Uint8List glb, String material, Color color) {
    final (Map<String, Object?> json, ByteData _) = _split(glb);
    final ByteData data = ByteData.sublistView(glb);
    final int jsonLength = data.getUint32(12, Endian.little);
    for (final Object? m
        in (json['materials'] as List<Object?>?) ?? const <Object?>[]) {
      final Map<String, Object?> entry = m! as Map<String, Object?>;
      if (entry['name'] != material) continue;
      final Map<String, Object?> pbr =
          (entry['pbrMetallicRoughness'] as Map<String, Object?>?) ??
          <String, Object?>{};
      pbr['baseColorFactor'] = <double>[
        _toLinear(color.r),
        _toLinear(color.g),
        _toLinear(color.b),
        color.a,
      ];
      entry['pbrMetallicRoughness'] = pbr;
    }
    final List<int> encoded = utf8.encode(jsonEncode(json));
    final int padded = (encoded.length + 3) & ~3;
    final Uint8List rest = glb.sublist(20 + jsonLength);
    final ByteData header = ByteData(20)
      ..setUint32(0, _magic, Endian.little)
      ..setUint32(4, 2, Endian.little)
      ..setUint32(8, 20 + padded + rest.length, Endian.little)
      ..setUint32(12, padded, Endian.little)
      ..setUint32(16, _json, Endian.little);
    return (BytesBuilder(copy: false)
          ..add(header.buffer.asUint8List())
          ..add(encoded)
          ..add(List<int>.filled(padded - encoded.length, 0x20))
          ..add(rest))
        .toBytes();
  }

  static GlbPart _part(Map<String, Object?>? material, Float32List positions) {
    final Map<String, Object?> pbr =
        (material?['pbrMetallicRoughness'] as Map<String, Object?>?) ??
        const <String, Object?>{};
    final List<double> base =
        ((pbr['baseColorFactor'] as List<Object?>?) ??
                const <Object?>[1.0, 1.0, 1.0, 1.0])
            .map((Object? v) => (v! as num).toDouble())
            .toList();
    // Textured materials (tyres, rotors) fall back to a neutral dark color.
    final bool textured = pbr['baseColorTexture'] != null;
    return GlbPart(
      material: material?['name'] as String? ?? '',
      color: textured
          ? const Color(0xFF26282C)
          : Color.from(
              alpha: base[3],
              red: _toSrgb(base[0]),
              green: _toSrgb(base[1]),
              blue: _toSrgb(base[2]),
            ),
      metallic: (pbr['metallicFactor'] as num? ?? 1).toDouble(),
      positions: positions,
    );
  }

  static (Map<String, Object?>, ByteData) _split(Uint8List glb) {
    final ByteData data = ByteData.sublistView(glb);
    if (glb.length < 20 || data.getUint32(0, Endian.little) != _magic) {
      throw const FormatException('Not a binary glTF file');
    }
    final int jsonLength = data.getUint32(12, Endian.little);
    final Map<String, Object?> json = jsonDecode(
      utf8.decode(glb.sublist(20, 20 + jsonLength)),
    ) as Map<String, Object?>;
    final int binStart = 20 + jsonLength;
    final ByteData bin = binStart + 8 <= glb.length
        ? ByteData.sublistView(
            glb,
            binStart + 8,
            binStart + 8 + data.getUint32(binStart, Endian.little),
          )
        : ByteData(0);
    return (json, bin);
  }

  static Float32List _floats(
    Map<String, Object?> json,
    ByteData bin,
    int accessorIndex,
  ) {
    final (int offset, int count, int stride, int _) = _view(
      json,
      accessorIndex,
      3 * 4,
    );
    final Float32List out = Float32List(count * 3);
    for (int i = 0; i < count; i++) {
      for (int c = 0; c < 3; c++) {
        out[i * 3 + c] = bin.getFloat32(
          offset + i * stride + c * 4,
          Endian.little,
        );
      }
    }
    return out;
  }

  static List<int> _ints(
    Map<String, Object?> json,
    ByteData bin,
    int accessorIndex,
  ) {
    final Map<String, Object?> accessor =
        (json['accessors']! as List<Object?>)[accessorIndex]!
            as Map<String, Object?>;
    final int type = accessor['componentType']! as int;
    final int size = switch (type) {
      5121 => 1,
      5123 => 2,
      _ => 4,
    };
    final (int offset, int count, int stride, int _) = _view(
      json,
      accessorIndex,
      size,
    );
    return List<int>.generate(count, (int i) {
      final int at = offset + i * stride;
      return switch (size) {
        1 => bin.getUint8(at),
        2 => bin.getUint16(at, Endian.little),
        _ => bin.getUint32(at, Endian.little),
      };
    });
  }

  static (int, int, int, int) _view(
    Map<String, Object?> json,
    int accessorIndex,
    int elementSize,
  ) {
    final Map<String, Object?> accessor =
        (json['accessors']! as List<Object?>)[accessorIndex]!
            as Map<String, Object?>;
    final Map<String, Object?> view =
        (json['bufferViews']! as List<Object?>)[accessor['bufferView']! as int]!
            as Map<String, Object?>;
    final int offset =
        (view['byteOffset'] as int? ?? 0) +
        (accessor['byteOffset'] as int? ?? 0);
    final int stride = view['byteStride'] as int? ?? elementSize;
    return (offset, accessor['count']! as int, stride, elementSize);
  }

  static Float64List _identity() => Float64List.fromList(<double>[
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
    0,
    0,
    0,
    0,
    1,
  ]);

  /// The node's local transform, column-major.
  static Float64List _local(Map<String, Object?> node) {
    final List<Object?>? matrix = node['matrix'] as List<Object?>?;
    if (matrix != null) {
      return Float64List.fromList(
        matrix.map((Object? v) => (v! as num).toDouble()).toList(),
      );
    }
    List<double> read(String key, List<double> fallback) =>
        (node[key] as List<Object?>?)
            ?.map((Object? v) => (v! as num).toDouble())
            .toList() ??
        fallback;
    final List<double> t = read('translation', <double>[0, 0, 0]);
    final List<double> r = read('rotation', <double>[0, 0, 0, 1]);
    final List<double> s = read('scale', <double>[1, 1, 1]);
    final double x = r[0], y = r[1], z = r[2], w = r[3];
    return Float64List.fromList(<double>[
      (1 - 2 * (y * y + z * z)) * s[0],
      (2 * (x * y + z * w)) * s[0],
      (2 * (x * z - y * w)) * s[0],
      0,
      (2 * (x * y - z * w)) * s[1],
      (1 - 2 * (x * x + z * z)) * s[1],
      (2 * (y * z + x * w)) * s[1],
      0,
      (2 * (x * z + y * w)) * s[2],
      (2 * (y * z - x * w)) * s[2],
      (1 - 2 * (x * x + y * y)) * s[2],
      0,
      t[0],
      t[1],
      t[2],
      1,
    ]);
  }

  static Float64List _multiply(Float64List a, Float64List b) {
    final Float64List out = Float64List(16);
    for (int c = 0; c < 4; c++) {
      for (int r = 0; r < 4; r++) {
        double sum = 0;
        for (int k = 0; k < 4; k++) {
          sum += a[k * 4 + r] * b[c * 4 + k];
        }
        out[c * 4 + r] = sum;
      }
    }
    return out;
  }

  static double _toSrgb(double linear) =>
      math.pow(linear.clamp(0, 1), 1 / 2.2).toDouble();

  static double _toLinear(double srgb) =>
      math.pow(srgb.clamp(0, 1), 2.2).toDouble();
}
