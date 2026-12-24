import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/ui/map/signs/toll_glb_builder.dart';
import 'package:roadway/src/core/ui/map/signs/toll_model_files.dart';

typedef _Json = Map<String, Object?>;

/// One primitive read back from the file.
final class _Primitive {
  _Primitive(this.positions, this.normals, this.indices, this.min, this.max);

  final Float32List positions;
  final Float32List normals;
  final Uint32List indices;
  final List<double> min;
  final List<double> max;
}

List<_Json> _list(_Json json, String key) =>
    (json[key]! as List<Object?>).cast<_Json>();

void main() {
  final TollGlbBuilder builder = TollGlbBuilder();
  final Uint8List glb = builder.build();
  final ByteData data = ByteData.sublistView(glb);
  final int jsonLength = data.getUint32(12, Endian.little);
  final int binStart = 20 + jsonLength + 8;
  final _Json json =
      jsonDecode(utf8.decode(glb.sublist(20, 20 + jsonLength))) as _Json;
  final List<_Json> accessors = _list(json, 'accessors');
  final List<_Json> views = _list(json, 'bufferViews');

  // Copied out, so the typed lists start aligned.
  ByteBuffer bytesOf(int accessor) {
    final _Json view = views[accessors[accessor]['bufferView']! as int];
    final int start = binStart + (view['byteOffset']! as int);
    return Uint8List.fromList(
      glb.sublist(start, start + (view['byteLength']! as int)),
    ).buffer;
  }

  List<double> bounds(int accessor, String key) => <double>[
    for (final Object? v in accessors[accessor][key]! as List<Object?>)
      (v! as num).toDouble(),
  ];

  final List<_Primitive> primitives = <_Primitive>[
    for (final _Json p in _list(_list(json, 'meshes').single, 'primitives'))
      if (p['attributes'] case {
        'POSITION': final int position,
        'NORMAL': final int normal,
      })
        _Primitive(
          bytesOf(position).asFloat32List(),
          bytesOf(normal).asFloat32List(),
          bytesOf(p['indices']! as int).asUint32List(),
          bounds(position, 'min'),
          bounds(position, 'max'),
        ),
  ];

  test('is a glTF 2.0 binary with aligned chunks that add up', () {
    expect(data.getUint32(0, Endian.little), 0x46546C67);
    expect(data.getUint32(4, Endian.little), 2);
    expect(data.getUint32(8, Endian.little), glb.length);
    expect(data.getUint32(16, Endian.little), 0x4E4F534A);
    expect(jsonLength % 4, 0);
    final int binLength = data.getUint32(binStart - 8, Endian.little);
    expect(data.getUint32(binStart - 4, Endian.little), 0x004E4942);
    expect(binLength % 4, 0);
    expect(binStart + binLength, glb.length);
    expect(_list(json, 'buffers').single['byteLength'], binLength);
  });

  test('accessors fit their views and views fit the buffer', () {
    final int binLength = glb.length - binStart;
    for (final _Json accessor in accessors) {
      final _Json view = views[accessor['bufferView']! as int];
      final int offset = view['byteOffset']! as int;
      final int length = view['byteLength']! as int;
      final int components = accessor['type'] == 'VEC3' ? 3 : 1;
      expect(offset % 4, 0);
      expect(offset + length, lessThanOrEqualTo(binLength));
      expect((accessor['count']! as int) * components * 4, length);
    }
  });

  test('declared bounds are the real ones', () {
    for (final _Primitive p in primitives) {
      for (int axis = 0; axis < 3; axis++) {
        double min = double.infinity;
        double max = -double.infinity;
        for (int i = axis; i < p.positions.length; i += 3) {
          min = math.min(min, p.positions[i]);
          max = math.max(max, p.positions[i]);
        }
        expect(p.min[axis], min);
        expect(p.max[axis], max);
      }
    }
  });

  test('indices are in range and normals are unit and match the winding', () {
    for (final _Primitive p in primitives) {
      final int count = p.positions.length ~/ 3;
      expect(p.normals.length, p.positions.length);
      expect(p.indices.length % 3, 0);
      List<double> at(Float32List list, int i) =>
          list.sublist(3 * i, 3 * i + 3);
      for (int t = 0; t < p.indices.length; t += 3) {
        final List<int> ids = p.indices.sublist(t, t + 3);
        for (final int i in ids) {
          expect(i, lessThan(count));
        }
        final List<double> a = at(p.positions, ids[0]);
        final List<double> b = at(p.positions, ids[1]);
        final List<double> c = at(p.positions, ids[2]);
        final List<double> u = <double>[
          for (int k = 0; k < 3; k++) b[k] - a[k],
        ];
        final List<double> v = <double>[
          for (int k = 0; k < 3; k++) c[k] - a[k],
        ];
        final List<double> face = <double>[
          u[1] * v[2] - u[2] * v[1],
          u[2] * v[0] - u[0] * v[2],
          u[0] * v[1] - u[1] * v[0],
        ];
        for (final int i in ids) {
          final List<double> n = at(p.normals, i);
          final double length = math.sqrt(
            n[0] * n[0] + n[1] * n[1] + n[2] * n[2],
          );
          expect(length, closeTo(1, 1e-4));
          expect(
            n[0] * face[0] + n[1] * face[1] + n[2] * face[2],
            greaterThan(0),
          );
        }
      }
    }
  });

  test('is a three lane plaza a phone can draw', () {
    double low(int axis) =>
        primitives.map((_Primitive p) => p.min[axis]).reduce(math.min);
    double high(int axis) =>
        primitives.map((_Primitive p) => p.max[axis]).reduce(math.max);

    expect(low(1), 0);
    expect(high(1), closeTo(TollModelFiles.roofHeight, 0.01));
    expect(high(0) - low(0), closeTo(14, 0.1));
    expect(high(2) - low(2), closeTo(19.5, 0.3));
    expect(builder.triangleCount, lessThan(6000));

    // The middle lane is open: nothing where a truck passes.
    for (final _Primitive p in primitives) {
      for (int i = 0; i < p.positions.length; i += 3) {
        final bool inLane =
            p.positions[i + 2].abs() < 1.3 && p.positions[i + 1] < 4.2;
        expect(inLane, isFalse);
      }
    }
  });

  test('writes the file once', () async {
    final Future<Uri> first = TollModelFiles.uri();
    expect(TollModelFiles.uri(), same(first));
    final Uri uri = await first;
    expect(uri.scheme, 'file');
    expect(await File.fromUri(uri).readAsBytes(), glb);
  });
}
