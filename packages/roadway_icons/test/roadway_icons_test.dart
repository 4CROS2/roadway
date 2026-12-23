import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// Reads the code points mapped by a TrueType `cmap` format 4 subtable.
Set<int> _cmapCodePoints(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final numTables = data.getUint16(4);
  int? cmapOffset;
  for (var i = 0; i < numTables; i++) {
    final record = 12 + i * 16;
    final tag = String.fromCharCodes(bytes.sublist(record, record + 4));
    if (tag == 'cmap') cmapOffset = data.getUint32(record + 8);
  }
  if (cmapOffset == null) throw StateError('no cmap table');

  final subtables = data.getUint16(cmapOffset + 2);
  final codePoints = <int>{};
  for (var i = 0; i < subtables; i++) {
    final sub = cmapOffset + data.getUint32(cmapOffset + 4 + i * 8 + 4);
    if (data.getUint16(sub) != 4) continue;
    final segX2 = data.getUint16(sub + 6);
    final ends = sub + 14;
    final starts = ends + segX2 + 2;
    final deltas = starts + segX2;
    final rangeOffsets = deltas + segX2;
    for (var s = 0; s < segX2 ~/ 2; s++) {
      final end = data.getUint16(ends + s * 2);
      final start = data.getUint16(starts + s * 2);
      final delta = data.getInt16(deltas + s * 2);
      final rangeOffset = data.getUint16(rangeOffsets + s * 2);
      for (var c = start; c <= end && c != 0xFFFF; c++) {
        final int glyph;
        if (rangeOffset == 0) {
          glyph = (c + delta) & 0xFFFF;
        } else {
          final at = rangeOffsets + s * 2 + rangeOffset + (c - start) * 2;
          final raw = data.getUint16(at);
          glyph = raw == 0 ? 0 : (raw + delta) & 0xFFFF;
        }
        if (glyph != 0) codePoints.add(c);
      }
    }
  }
  return codePoints;
}

void main() {
  final icons = RoadwayIcons.values;

  test('every code point is distinct and inside the PUA', () {
    final codePoints = [
      for (final icon in icons.values) ...[
        icon.primary.codePoint,
        icon.secondary.codePoint,
      ],
    ];
    expect(codePoints.toSet(), hasLength(codePoints.length));
    for (final cp in codePoints) {
      expect(cp, inInclusiveRange(0xE000, 0xF8FF));
    }
  });

  test('code points follow manifest order in primary/secondary pairs', () {
    var i = 0;
    for (final icon in icons.values) {
      expect(icon.primary.codePoint, 0xE000 + 2 * i);
      expect(icon.secondary.codePoint, 0xE000 + 2 * i + 1);
      i++;
    }
  });

  test('glyphs point at the packaged font', () {
    for (final icon in icons.values) {
      for (final glyph in [icon.primary, icon.secondary]) {
        expect(glyph.fontFamily, kRoadwayIconsFontFamily);
        expect(glyph.fontPackage, kRoadwayIconsFontPackage);
        expect(glyph.matchTextDirection, isFalse);
      }
    }
  });

  test('the TTF maps every code point and nothing else', () {
    final mapped = _cmapCodePoints(
      File('fonts/RoadwayIcons.ttf').readAsBytesSync(),
    );
    final expected = {
      for (final icon in icons.values) ...{
        icon.primary.codePoint,
        icon.secondary.codePoint,
      },
    };
    expect(mapped, expected);
  });

  test('manifest and generated Dart stay in sync', () {
    final manifest = File('tool/icons.txt')
        .readAsLinesSync()
        .map((l) => l.trim())
        .where((l) => l.isNotEmpty && !l.startsWith('#'))
        .map((l) => l.split(RegExp(r'\s+')).first)
        .toList();
    expect(icons.keys.toList(), manifest);
  });
}
