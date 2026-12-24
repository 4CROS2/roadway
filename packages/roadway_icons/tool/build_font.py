"""Builds the RoadwayIcons duotone TTF and its Dart bindings.

Usage (normally via tool/build_font.sh):
    python build_font.py <package_root>
    python build_font.py <package_root> --import <npm_package_dir>

Reads tool/icons.txt (ordered manifest). Every line is

    <dartName> <source> [fill=<terms>]

where <source> is `stock/<ExportName>` (base SVG in tool/svg/, generated from
the npm package that tool/build_font.sh downloads, by `--import`) or
`custom/<file>` (hand-drawn SVG in tool/custom/<file>.svg, versioned).

Each icon becomes two glyphs:
  - primary: every stroked element converted to a filled outline (stroke
    width, caps and joins as in the SVG) plus every element with a fill,
    all merged into one non-overlapping shape.
  - secondary: the interiors named by `fill=` (see below), minus the primary
    shape so the two layers never overlap. No `fill=` means an empty glyph.

`fill=` is a comma-separated list of terms. A term is an element index
(0-based, document order) or `@<file>` (every element of the hand-drawn
tool/custom/<file>.svg), optionally prefixed with `-` to subtract it, and
optionally followed by `[x0,y0,x1,y1]` to clip it to that rectangle (24-unit
grid). The element's geometry is filled with every subpath closed, so an open
outline (a cloud with a gap, a bracket) fills as if its ends were joined.
Elements with `data-layer="secondary"` are only used through `fill=`; they
never draw in the primary glyph.

Writes fonts/RoadwayIcons.ttf and lib/src/roadway_icons.g.dart. Code points
are assigned by manifest order: icon i gets U+E000 + 2i (primary) and
U+E000 + 2i + 1 (secondary). The output is deterministic.
"""

import os
import re
import sys
import xml.etree.ElementTree as ET

import pathops
from fontTools.fontBuilder import FontBuilder
from fontTools.misc.timeTools import timestampFromString
from fontTools.pens.basePen import AbstractPen
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path

FAMILY = "RoadwayIcons"
PUA_START = 0xE000
UPM = 1024
GRID = 24
SCALE = UPM / GRID
SVG_NS = "{http://www.w3.org/2000/svg}"
SOURCES = ("stock", "custom")

CAPS = {
    "butt": pathops.LineCap.BUTT_CAP,
    "round": pathops.LineCap.ROUND_CAP,
    "square": pathops.LineCap.SQUARE_CAP,
}
JOINS = {
    "miter": pathops.LineJoin.MITER_JOIN,
    "round": pathops.LineJoin.ROUND_JOIN,
    "bevel": pathops.LineJoin.BEVEL_JOIN,
}
TERM = re.compile(
    r"^(-?)(\d+|@[\w-]+)(?:\[([\d.]+),([\d.]+),([\d.]+),([\d.]+)\])?$"
)


# ---------------------------------------------------------------- manifest


def read_manifest(path):
    icons = []
    seen_dart = set()
    with open(path, encoding="utf-8") as f:
        for lineno, raw in enumerate(f, 1):
            line = raw.strip()
            if not line or line.startswith("#"):
                continue
            parts = line.split()
            if len(parts) not in (2, 3):
                sys.exit(f"icons.txt:{lineno}: expected '<dartName> <source> [fill=...]'")
            dart_name, src = parts[:2]
            kind, _, name = src.partition("/")
            if kind not in SOURCES or not name:
                sys.exit(f"icons.txt:{lineno}: source must be stock/<Name> or custom/<file>")
            fill = []
            if len(parts) == 3:
                if not parts[2].startswith("fill="):
                    sys.exit(f"icons.txt:{lineno}: third column must be fill=<terms>")
                for term in re.split(r",(?![^\[]*\])", parts[2][5:]):
                    m = TERM.match(term)
                    if not m:
                        sys.exit(f"icons.txt:{lineno}: bad fill term '{term}'")
                    sign, idx, *clip = m.groups()
                    fill.append(
                        (
                            sign != "-",
                            idx[1:] if idx.startswith("@") else int(idx),
                            tuple(float(c) for c in clip) if clip[0] else None,
                        )
                    )
            if dart_name in seen_dart:
                sys.exit(f"icons.txt:{lineno}: duplicate Dart name '{dart_name}'")
            seen_dart.add(dart_name)
            icons.append((dart_name, kind, name, fill))
    return icons


def svg_path(tool, kind, name):
    if kind == "stock":
        return os.path.join(tool, "svg", f"{name}.svg")
    return os.path.join(tool, "custom", f"{name}.svg")


# ------------------------------------------------------------ npm import


def import_stock(root, package_dir):
    """Converts the JS icon modules of the base npm package to SVG."""
    tool = os.path.join(root, "tool")
    out_dir = os.path.join(tool, "svg")
    os.makedirs(out_dir, exist_ok=True)
    esm = os.path.join(package_dir, "dist", "esm")
    count = 0
    for _, kind, name, _ in read_manifest(os.path.join(tool, "icons.txt")):
        if kind != "stock":
            continue
        js = os.path.join(esm, f"{name}.js")
        if not os.path.isfile(js):
            sys.exit(f"{name}: not found in the base npm package")
        with open(js, encoding="utf-8") as f:
            src = f.read()
        lines = [
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24"'
            ' width="24" height="24" fill="none">'
        ]
        for tag, body in re.findall(r'\["(\w+)",\s*\{(.*?)\}\]', src):
            attrs = []
            for key, value in re.findall(r'(\w+):\s*"([^"]*)"', body):
                if key == "key":
                    continue
                key = re.sub(r"([A-Z])", lambda m: "-" + m.group(1).lower(), key)
                attrs.append(f'{key}="{value}"')
            lines.append(f"  <{tag} {' '.join(attrs)}/>")
        lines.append("</svg>")
        with open(os.path.join(out_dir, f"{name}.svg"), "w", encoding="utf-8") as f:
            f.write("\n".join(lines) + "\n")
        count += 1
    print(f"Imported {count} base SVGs into tool/svg/.")


# -------------------------------------------------------------- geometry


class _ClosingPen(AbstractPen):
    """Forwards to another pen, closing every subpath (for fills)."""

    def __init__(self, other):
        self.other = other

    def moveTo(self, pt):
        self.other.moveTo(pt)

    def lineTo(self, pt):
        self.other.lineTo(pt)

    def curveTo(self, *pts):
        self.other.curveTo(*pts)

    def qCurveTo(self, *pts):
        self.other.qCurveTo(*pts)

    def closePath(self):
        self.other.closePath()

    def endPath(self):
        self.other.closePath()

    def addComponent(self, *args):
        raise NotImplementedError


def _f(el, name, default=0.0):
    return float(el.get(name, default))


def element_d(el, tag):
    if tag == "path":
        return el.get("d")
    if tag in ("circle", "ellipse"):
        cx, cy = _f(el, "cx"), _f(el, "cy")
        rx = _f(el, "r") if tag == "circle" else _f(el, "rx")
        ry = _f(el, "r") if tag == "circle" else _f(el, "ry")
        return (
            f"M{cx - rx} {cy}A{rx} {ry} 0 1 0 {cx + rx} {cy}"
            f"A{rx} {ry} 0 1 0 {cx - rx} {cy}Z"
        )
    if tag == "rect":
        x, y, w, h = _f(el, "x"), _f(el, "y"), _f(el, "width"), _f(el, "height")
        rx = min(_f(el, "rx", el.get("ry", 0)), w / 2)
        ry = min(_f(el, "ry", el.get("rx", 0)), h / 2)
        if not rx:
            return f"M{x} {y}H{x + w}V{y + h}H{x}Z"
        return (
            f"M{x + rx} {y}H{x + w - rx}A{rx} {ry} 0 0 1 {x + w} {y + ry}"
            f"V{y + h - ry}A{rx} {ry} 0 0 1 {x + w - rx} {y + h}H{x + rx}"
            f"A{rx} {ry} 0 0 1 {x} {y + h - ry}V{y + ry}"
            f"A{rx} {ry} 0 0 1 {x + rx} {y}Z"
        )
    if tag == "line":
        return f"M{_f(el, 'x1')} {_f(el, 'y1')}L{_f(el, 'x2')} {_f(el, 'y2')}"
    sys.exit(f"unsupported element <{tag}>")


def to_path(d, closed):
    """SVG path data (24-unit, y-down) -> pathops.Path in font units, y-up."""
    path = pathops.Path()
    pen = path.getPen()
    if closed:
        pen = _ClosingPen(pen)
    parse_path(d, TransformPen(pen, (SCALE, 0, 0, -SCALE, 0, UPM)))
    return path


def rect_path(x0, y0, x1, y1):
    path = pathops.Path()
    path.moveTo(x0 * SCALE, UPM - y0 * SCALE)
    path.lineTo(x1 * SCALE, UPM - y0 * SCALE)
    path.lineTo(x1 * SCALE, UPM - y1 * SCALE)
    path.lineTo(x0 * SCALE, UPM - y1 * SCALE)
    path.close()
    return path


def union(paths):
    acc = pathops.Path()
    for p in paths:
        acc = pathops.op(acc, p, pathops.PathOp.UNION, clockwise=True)
    return acc


def read_elements(svg_file):
    root = ET.parse(svg_file).getroot()
    if root.get("viewBox") != f"0 0 {GRID} {GRID}":
        sys.exit(f"{svg_file}: viewBox must be '0 0 {GRID} {GRID}'")
    elements = []
    for el in root.iter():
        tag = el.tag.replace(SVG_NS, "")
        if tag in ("svg", "title", "desc"):
            continue
        if tag == "g":
            sys.exit(f"{svg_file}: <g> is not supported, keep elements flat")
        if el.get("transform"):
            sys.exit(f"{svg_file}: transform attributes are not supported")
        elements.append((tag, el))
    return elements


def fill_shape(tool, elements, svg_file, ref):
    """Closed fill geometry of one `fill=` term (index or @file)."""
    if isinstance(ref, str):
        extra = os.path.join(tool, "custom", f"{ref}.svg")
        return union(
            to_path(element_d(el, tag), closed=True)
            for tag, el in read_elements(extra)
        )
    if ref >= len(elements):
        sys.exit(f"{svg_file}: fill index {ref} out of range")
    tag, el = elements[ref]
    return to_path(element_d(el, tag), closed=True)


def build_layers(tool, svg_file, fill_terms):
    elements = read_elements(svg_file)
    primary = []
    for tag, el in elements:
        if el.get("data-layer") == "secondary":
            continue
        d = element_d(el, tag)
        stroke = el.get("stroke")
        if stroke not in (None, "none"):
            p = to_path(d, closed=False)
            p.stroke(
                float(el.get("stroke-width", 1)) * SCALE,
                CAPS[el.get("stroke-linecap", "butt")],
                JOINS[el.get("stroke-linejoin", "miter")],
                4,
            )
            p.convertConicsToQuads()
            primary.append(p)
        if el.get("fill") not in (None, "none"):
            p = to_path(d, closed=True)
            if el.get("fill-rule") == "evenodd":
                p.fillType = pathops.FillType.EVEN_ODD
            primary.append(p)
    if not primary:
        sys.exit(f"{svg_file}: no primary layer")
    primary = union(primary)

    adds, subs = [], []
    for positive, ref, clip in fill_terms:
        p = fill_shape(tool, elements, svg_file, ref)
        if clip:
            p = pathops.op(p, rect_path(*clip), pathops.PathOp.INTERSECTION)
        (adds if positive else subs).append(p)
    secondary = union(adds)
    for p in subs + [primary]:
        secondary = pathops.op(
            secondary, p, pathops.PathOp.DIFFERENCE, clockwise=True
        )
    return primary, secondary


def to_glyph(path):
    pen = TTGlyphPen(None)
    path.draw(Cu2QuPen(pen, max_err=1.0, reverse_direction=False))
    return pen.glyph()


# ---------------------------------------------------------------- output


def dart_hex(cp):
    return f"0x{cp:x}"


def write_dart(icons, out_path):
    lines = [
        "// GENERATED CODE - DO NOT MODIFY BY HAND.",
        "// Run `tool/build_font.sh` to regenerate from `tool/icons.txt`.",
        "",
        "part of '../roadway_icons.dart';",
        "",
        "/// Two-tone icons from the RoadwayIcons font.",
        "///",
        "/// Render them with [DuotoneIcon]. Each value also exposes",
        "/// [DuotoneIconData.primary] for a plain one-color [Icon].",
        "@staticIconProvider",
        "abstract final class RoadwayIcons {",
    ]
    for i, (dart_name, kind, name, _) in enumerate(icons):
        p = PUA_START + 2 * i
        lines += [
            f"  /// Roadway `{dart_name}` icon (duotone).",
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
    lines += [f"    '{icon[0]}': {icon[0]}," for icon in icons]
    lines += ["  };", "}", ""]
    with open(out_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))


def build(root):
    tool = os.path.join(root, "tool")
    icons = read_manifest(os.path.join(tool, "icons.txt"))

    glyph_order = [".notdef"]
    cmap, glyphs = {}, {".notdef": TTGlyphPen(None).glyph()}
    for i, (dart_name, kind, name, fill) in enumerate(icons):
        primary, secondary = build_layers(tool, svg_path(tool, kind, name), fill)
        for suffix, layer, cp in (
            ("", primary, PUA_START + 2 * i),
            ("_secondary", secondary, PUA_START + 2 * i + 1),
        ):
            glyph_name = f"{dart_name}{suffix}"
            glyph_order.append(glyph_name)
            glyphs[glyph_name] = to_glyph(layer)
            cmap[cp] = glyph_name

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
            "version": "Version 2.0",
            "licenseDescription": (
                "Glyphs based on Hugeicons free icons (MIT, Copyright (c) 2025"
                " Hugeicons) plus custom Roadway glyphs."
            ),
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
    args = sys.argv[1:]
    if len(args) == 3 and args[1] == "--import":
        import_stock(os.path.abspath(args[0]), os.path.abspath(args[2]))
    elif len(args) == 1:
        build(os.path.abspath(args[0]))
    else:
        sys.exit("usage: build_font.py <package_root> [--import <npm_package_dir>]")
