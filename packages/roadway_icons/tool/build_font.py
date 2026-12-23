"""Builds the RoadwayIcons duotone TTF and its Dart bindings.

Usage (normally via tool/build_font.sh):
    python tool/build_font.py <package_root>

Reads tool/icons.txt (ordered manifest) and tool/svg/<phosphor>-duotone.svg,
splits every icon into a primary glyph (the outline paths) and a secondary
glyph (the paths with an `opacity` attribute, drawn at full opacity in the
font), and writes:
  - fonts/RoadwayIcons.ttf
  - lib/src/roadway_icons.g.dart

Code points are assigned by manifest order: icon i gets U+E000 + 2i (primary)
and U+E000 + 2i + 1 (secondary). The output is deterministic.
"""

import os
import sys
import xml.etree.ElementTree as ET

from fontTools.fontBuilder import FontBuilder
from fontTools.misc.timeTools import timestampFromString
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path

FAMILY = "RoadwayIcons"
PACKAGE = "roadway_icons"
PUA_START = 0xE000
UPM = 1024
VIEWBOX = 256
SCALE = UPM / VIEWBOX
SVG_NS = "{http://www.w3.org/2000/svg}"


def read_manifest(path):
    icons = []
    seen_dart, seen_src = set(), set()
    with open(path, encoding="utf-8") as f:
        for lineno, raw in enumerate(f, 1):
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            parts = line.split()
            if len(parts) != 2:
                sys.exit(f"icons.txt:{lineno}: expected '<dartName> <phosphorName>'")
            dart_name, src = parts
            if dart_name in seen_dart:
                sys.exit(f"icons.txt:{lineno}: duplicate Dart name '{dart_name}'")
            if src in seen_src:
                sys.exit(f"icons.txt:{lineno}: duplicate Phosphor icon '{src}'")
            seen_dart.add(dart_name)
            seen_src.add(src)
            icons.append((dart_name, src))
    return icons


def split_layers(svg_path):
    root = ET.parse(svg_path).getroot()
    if root.get("viewBox") != f"0 0 {VIEWBOX} {VIEWBOX}":
        sys.exit(f"{svg_path}: unexpected viewBox {root.get('viewBox')}")
    primary, secondary = [], []
    for el in root.iter():
        tag = el.tag.replace(SVG_NS, "")
        if tag == "svg":
            continue
        if tag != "path":
            sys.exit(f"{svg_path}: unsupported element <{tag}> (only <path>)")
        if el.get("stroke") not in (None, "none"):
            sys.exit(f"{svg_path}: stroked paths are not supported")
        (secondary if el.get("opacity") is not None else primary).append(el.get("d"))
    if not primary:
        sys.exit(f"{svg_path}: no primary layer")
    return primary, secondary


def draw_glyph(path_data):
    pen = TTGlyphPen(None)
    # SVG is y-down in a 256 box; the font is y-up in a 1024 em with the
    # baseline at 0, so the icon fills [0, UPM] vertically.
    quad = Cu2QuPen(pen, max_err=0.5, reverse_direction=False)
    transform = TransformPen(quad, (SCALE, 0, 0, -SCALE, 0, UPM))
    for d in path_data:
        parse_path(d, transform)
    return pen.glyph()


def dart_hex(cp):
    return f"0x{cp:x}"


def write_dart(icons, out_path):
    lines = [
        "// GENERATED CODE - DO NOT MODIFY BY HAND.",
        "// Run `tool/build_font.sh` to regenerate from `tool/icons.txt`.",
        "",
        "part of '../roadway_icons.dart';",
        "",
        "/// Two-tone icons from the RoadwayIcons font (Phosphor duotone art).",
        "///",
        "/// Render them with [DuotoneIcon]. Each value also exposes",
        "/// [DuotoneIconData.primary] for a plain one-color [Icon].",
        "@staticIconProvider",
        "abstract final class RoadwayIcons {",
    ]
    for i, (dart_name, src) in enumerate(icons):
        p = PUA_START + 2 * i
        lines += [
            f"  /// Phosphor `{src}` (duotone).",
            f"  static const DuotoneIconData {dart_name} = DuotoneIconData(",
            f"    IconData({dart_hex(p)}, fontFamily: kRoadwayIconsFontFamily, fontPackage: kRoadwayIconsFontPackage),",
            f"    IconData({dart_hex(p + 1)}, fontFamily: kRoadwayIconsFontFamily, fontPackage: kRoadwayIconsFontPackage),",
            "  );",
            "",
        ]
    lines += [
        "  /// Every icon, keyed by its Dart name, in code point order.",
        "  static const Map<String, DuotoneIconData> values = {",
    ]
    lines += [f"    '{n}': {n}," for n, _ in icons]
    lines += ["  };", "}", ""]
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


def build(root):
    tool = os.path.join(root, "tool")
    icons = read_manifest(os.path.join(tool, "icons.txt"))

    glyph_order = [".notdef"]
    cmap, glyphs = {}, {".notdef": TTGlyphPen(None).glyph()}
    for i, (dart_name, src) in enumerate(icons):
        primary, secondary = split_layers(
            os.path.join(tool, "svg", f"{src}-duotone.svg")
        )
        for suffix, layer, cp in (
            ("", primary, PUA_START + 2 * i),
            ("_secondary", secondary, PUA_START + 2 * i + 1),
        ):
            name = f"{dart_name}{suffix}"
            glyph_order.append(name)
            glyphs[name] = draw_glyph(layer)
            cmap[cp] = name

    fb = FontBuilder(UPM, isTTF=True)
    fb.setupGlyphOrder(glyph_order)
    fb.setupCharacterMap(cmap)
    fb.setupGlyf(glyphs)
    glyf = fb.font["glyf"]
    metrics = {}
    for name in glyph_order:
        g = glyf[name]
        g.recalcBounds(glyf)
        metrics[name] = (UPM, getattr(g, "xMin", 0))
    fb.setupHorizontalMetrics(metrics)
    fb.setupHorizontalHeader(ascent=UPM, descent=0, lineGap=0)
    fb.setupNameTable(
        {
            "familyName": FAMILY,
            "styleName": "Regular",
            "uniqueFontIdentifier": f"{FAMILY}-Regular",
            "fullName": FAMILY,
            "psName": f"{FAMILY}-Regular",
            "version": "Version 1.0",
            "licenseDescription": "Glyphs from Phosphor Icons (MIT).",
        }
    )
    fb.setupOS2(
        sTypoAscender=UPM,
        sTypoDescender=0,
        sTypoLineGap=0,
        usWinAscent=UPM,
        usWinDescent=0,
        fsSelection=0x40 | 0x80,  # REGULAR | USE_TYPO_METRICS
        achVendID="RDWY",
        version=4,
    )
    fb.setupPost(keepGlyphNames=True)
    # Fixed timestamps keep the binary reproducible.
    fb.font.recalcTimestamp = False
    fixed = timestampFromString("Mon Jan  1 00:00:00 2024")
    fb.font["head"].created = fixed
    fb.font["head"].modified = fixed
    fb.save(os.path.join(root, "fonts", f"{FAMILY}.ttf"))

    write_dart(icons, os.path.join(root, "lib", "src", "roadway_icons.g.dart"))
    print(f"Built {len(icons)} icons ({len(cmap)} glyphs).")


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit("usage: build_font.py <package_root>")
    build(os.path.abspath(sys.argv[1]))
