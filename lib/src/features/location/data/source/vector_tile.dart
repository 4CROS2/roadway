import 'dart:convert';
import 'dart:typed_data';

/// The parts of a Mapbox Vector Tile (protobuf, spec 2.1) Roadway reads:
/// layers, their features' properties and geometry in tile coordinates.
final class VectorTile {
  const VectorTile(this.layers);

  /// Decodes a tile; throws [FormatException] on malformed data.
  factory VectorTile.decode(Uint8List bytes) {
    final _Reader reader = _Reader(bytes);
    final List<TileLayer> layers = <TileLayer>[];
    while (!reader.done) {
      final (int field, int wire) = reader.tag();
      if (field == 3 && wire == 2) {
        layers.add(TileLayer._decode(reader.bytes()));
      } else {
        reader.skip(wire);
      }
    }
    return VectorTile(layers);
  }

  final List<TileLayer> layers;

  TileLayer? layer(String name) {
    for (final TileLayer layer in layers) {
      if (layer.name == name) return layer;
    }
    return null;
  }
}

enum TileGeometry { unknown, point, line, polygon }

final class TileLayer {
  const TileLayer({
    required this.name,
    required this.extent,
    required this.features,
  });

  factory TileLayer._decode(Uint8List bytes) {
    final _Reader reader = _Reader(bytes);
    String name = '';
    int extent = 4096;
    final List<String> keys = <String>[];
    final List<Object?> values = <Object?>[];
    final List<Uint8List> raw = <Uint8List>[];
    while (!reader.done) {
      final (int field, int wire) = reader.tag();
      switch ((field, wire)) {
        case (1, 2):
          name = reader.string();
        case (2, 2):
          raw.add(reader.bytes());
        case (3, 2):
          keys.add(reader.string());
        case (4, 2):
          values.add(_value(reader.bytes()));
        case (5, 0):
          extent = reader.varint();
        default:
          reader.skip(wire);
      }
    }
    return TileLayer(
      name: name,
      extent: extent,
      features: <TileFeature>[
        for (final Uint8List feature in raw)
          TileFeature._decode(feature, keys, values),
      ],
    );
  }

  final String name;

  /// Tile coordinates run from 0 to [extent] across the tile.
  final int extent;
  final List<TileFeature> features;

  static Object? _value(Uint8List bytes) {
    final _Reader reader = _Reader(bytes);
    Object? value;
    while (!reader.done) {
      final (int field, int wire) = reader.tag();
      switch ((field, wire)) {
        case (1, 2):
          value = reader.string();
        case (2, 5):
          value = reader.float32();
        case (3, 1):
          value = reader.float64();
        case (4, 0) || (5, 0):
          value = reader.varint();
        case (6, 0):
          final int n = reader.varint();
          value = (n >> 1) ^ -(n & 1);
        case (7, 0):
          value = reader.varint() != 0;
        default:
          reader.skip(wire);
      }
    }
    return value;
  }
}

final class TileFeature {
  const TileFeature({
    required this.type,
    required this.properties,
    required this.geometry,
  });

  factory TileFeature._decode(
    Uint8List bytes,
    List<String> keys,
    List<Object?> values,
  ) {
    final _Reader reader = _Reader(bytes);
    TileGeometry type = TileGeometry.unknown;
    List<int> tags = const <int>[];
    List<int> commands = const <int>[];
    while (!reader.done) {
      final (int field, int wire) = reader.tag();
      switch ((field, wire)) {
        case (2, 2):
          tags = reader.packed();
        case (3, 0):
          final int t = reader.varint();
          type = t < TileGeometry.values.length
              ? TileGeometry.values[t]
              : TileGeometry.unknown;
        case (4, 2):
          commands = reader.packed();
        default:
          reader.skip(wire);
      }
    }
    final Map<String, Object?> properties = <String, Object?>{
      for (int i = 0; i + 1 < tags.length; i += 2)
        if (tags[i] < keys.length && tags[i + 1] < values.length)
          keys[tags[i]]: values[tags[i + 1]],
    };
    return TileFeature(
      type: type,
      properties: properties,
      geometry: _geometry(commands),
    );
  }

  final TileGeometry type;
  final Map<String, Object?> properties;

  /// Lines or rings (closed, for polygons) as `(x, y)` tile coordinates.
  final List<List<(int, int)>> geometry;

  static List<List<(int, int)>> _geometry(List<int> commands) {
    final List<List<(int, int)>> parts = <List<(int, int)>>[];
    List<(int, int)>? current;
    int x = 0, y = 0, i = 0;
    int zigzag(int n) => (n >> 1) ^ -(n & 1);
    while (i < commands.length) {
      final int command = commands[i] & 0x7;
      final int count = commands[i] >> 3;
      i++;
      switch (command) {
        case 1: // MoveTo
        case 2: // LineTo
          for (int c = 0; c < count && i + 1 < commands.length; c++) {
            x += zigzag(commands[i++]);
            y += zigzag(commands[i++]);
            if (command == 1) {
              current = <(int, int)>[];
              parts.add(current);
            }
            current?.add((x, y));
          }
        case 7: // ClosePath
          if (current != null && current.isNotEmpty) current.add(current.first);
        default:
          throw const FormatException('Unknown geometry command');
      }
    }
    return parts;
  }
}

/// Protobuf wire-format reading: varints, length-delimited fields, fixed.
final class _Reader {
  _Reader(this._bytes);

  final Uint8List _bytes;
  int _offset = 0;

  bool get done => _offset >= _bytes.length;

  (int, int) tag() {
    final int key = varint();
    return (key >> 3, key & 0x7);
  }

  int varint() {
    int result = 0;
    int shift = 0;
    while (true) {
      if (_offset >= _bytes.length) {
        throw const FormatException('Truncated varint');
      }
      final int byte = _bytes[_offset++];
      result |= (byte & 0x7F) << shift;
      if (byte < 0x80) return result;
      shift += 7;
      if (shift > 63) throw const FormatException('Varint too long');
    }
  }

  Uint8List bytes() {
    final int length = varint();
    if (_offset + length > _bytes.length) {
      throw const FormatException('Truncated field');
    }
    final Uint8List slice = Uint8List.sublistView(
      _bytes,
      _offset,
      _offset + length,
    );
    _offset += length;
    return slice;
  }

  String string() => utf8.decode(bytes(), allowMalformed: true);

  List<int> packed() {
    final _Reader inner = _Reader(bytes());
    final List<int> values = <int>[];
    while (!inner.done) {
      values.add(inner.varint());
    }
    return values;
  }

  double float32() {
    final double value = ByteData.sublistView(
      _bytes,
      _offset,
      _offset + 4,
    ).getFloat32(0, Endian.little);
    _offset += 4;
    return value;
  }

  double float64() {
    final double value = ByteData.sublistView(
      _bytes,
      _offset,
      _offset + 8,
    ).getFloat64(0, Endian.little);
    _offset += 8;
    return value;
  }

  void skip(int wire) {
    switch (wire) {
      case 0:
        varint();
      case 1:
        _offset += 8;
      case 2:
        bytes();
      case 5:
        _offset += 4;
      default:
        throw FormatException('Unknown wire type $wire');
    }
  }
}
