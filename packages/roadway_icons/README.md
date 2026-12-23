# roadway_icons

Two-tone (duotone) icons for Roadway, drawn from a TTF icon font. Each icon is
two glyphs in the same font, an outline (**primary**) and a fill
(**secondary**), stacked by `DuotoneIcon`. Nothing is parsed at runtime: the
text engine rasterizes and caches the glyphs, they stay sharp at any size,
and Flutter's icon tree shaking keeps only the glyphs you use.

## Usage

```dart
import 'package:roadway_icons/roadway_icons.dart';

DuotoneIcon(RoadwayIcons.car, size: 28, color: scheme.primary);
DuotoneIcon(RoadwayIcons.gasPump, secondaryColor: scheme.tertiaryContainer);
Icon(RoadwayIcons.house.primary); // one-color outline in a plain Icon
```

`DuotoneIcon` behaves like `Icon`:

| Parameter | Default |
| --- | --- |
| `size` | `IconTheme.size`, then 24 |
| `color` (outline) | `IconTheme.color` |
| `secondaryColor` (fill) | `color` at `kDuotoneSecondaryOpacity` (0.25) of its alpha |
| `semanticLabel` | none (the two glyph layers are excluded from semantics) |
| `textDirection` | ambient `Directionality` |
| `shadows` | `IconTheme.shadows`, outline only |

`IconTheme.opacity` applies to both layers. `RoadwayIcons.values` maps every
Dart name to its `DuotoneIconData` (useful for pickers and galleries).

## Icons

Art is Phosphor Icons, duotone weight (`@phosphor-icons/core` 2.1.1).

| Dart name | Phosphor icon | Code points (primary / secondary) |
| --- | --- | --- |
| `RoadwayIcons.house` | `house` | U+E000 / U+E001 |
| `RoadwayIcons.search` | `magnifying-glass` | U+E002 / U+E003 |
| `RoadwayIcons.star` | `star` | U+E004 / U+E005 |
| `RoadwayIcons.heart` | `heart` | U+E006 / U+E007 |
| `RoadwayIcons.user` | `user` | U+E008 / U+E009 |
| `RoadwayIcons.userCircle` | `user-circle` | U+E00A / U+E00B |
| `RoadwayIcons.route` | `path` | U+E00C / U+E00D |
| `RoadwayIcons.map` | `map-trifold` | U+E00E / U+E00F |
| `RoadwayIcons.bed` | `bed` | U+E010 / U+E011 |
| `RoadwayIcons.gasPump` | `gas-pump` | U+E012 / U+E013 |
| `RoadwayIcons.lightning` | `lightning` | U+E014 / U+E015 |
| `RoadwayIcons.chargingStation` | `charging-station` | U+E016 / U+E017 |
| `RoadwayIcons.mapPin` | `map-pin` | U+E018 / U+E019 |
| `RoadwayIcons.car` | `car` | U+E01A / U+E01B |
| `RoadwayIcons.carProfile` | `car-profile` | U+E01C / U+E01D |
| `RoadwayIcons.gauge` | `gauge` | U+E01E / U+E01F |
| `RoadwayIcons.wallet` | `wallet` | U+E020 / U+E021 |
| `RoadwayIcons.calendar` | `calendar-blank` | U+E022 / U+E023 |
| `RoadwayIcons.clock` | `clock` | U+E024 / U+E025 |
| `RoadwayIcons.share` | `share-network` | U+E026 / U+E027 |
| `RoadwayIcons.export` | `export` | U+E028 / U+E029 |
| `RoadwayIcons.arrowLeft` | `arrow-left` | U+E02A / U+E02B |
| `RoadwayIcons.caretRight` | `caret-right` | U+E02C / U+E02D |
| `RoadwayIcons.caretLeft` | `caret-left` | U+E02E / U+E02F |
| `RoadwayIcons.close` | `x` | U+E030 / U+E031 |
| `RoadwayIcons.check` | `check` | U+E032 / U+E033 |
| `RoadwayIcons.plus` | `plus` | U+E034 / U+E035 |
| `RoadwayIcons.signIn` | `sign-in` | U+E036 / U+E037 |
| `RoadwayIcons.signOut` | `sign-out` | U+E038 / U+E039 |
| `RoadwayIcons.envelope` | `envelope-simple` | U+E03A / U+E03B |
| `RoadwayIcons.lock` | `lock-simple` | U+E03C / U+E03D |
| `RoadwayIcons.eye` | `eye` | U+E03E / U+E03F |
| `RoadwayIcons.eyeSlash` | `eye-slash` | U+E040 / U+E041 |
| `RoadwayIcons.appleLogo` | `apple-logo` | U+E042 / U+E043 |
| `RoadwayIcons.googleLogo` | `google-logo` | U+E044 / U+E045 |
| `RoadwayIcons.steeringWheel` | `steering-wheel` | U+E046 / U+E047 |
| `RoadwayIcons.palette` | `palette` | U+E048 / U+E049 |
| `RoadwayIcons.coffee` | `coffee` | U+E04A / U+E04B |
| `RoadwayIcons.gear` | `gear` | U+E04C / U+E04D |
| `RoadwayIcons.bell` | `bell` | U+E04E / U+E04F |
| `RoadwayIcons.flag` | `flag` | U+E050 / U+E051 |
| `RoadwayIcons.forkKnife` | `fork-knife` | U+E052 / U+E053 |
| `RoadwayIcons.navigationArrow` | `navigation-arrow` | U+E054 / U+E055 |
| `RoadwayIcons.crosshair` | `crosshair` | U+E056 / U+E057 |
| `RoadwayIcons.compass` | `compass` | U+E058 / U+E059 |
| `RoadwayIcons.mountains` | `mountains` | U+E05A / U+E05B |
| `RoadwayIcons.sun` | `sun` | U+E05C / U+E05D |
| `RoadwayIcons.moon` | `moon` | U+E05E / U+E05F |
| `RoadwayIcons.warningCircle` | `warning-circle` | U+E060 / U+E061 |
| `RoadwayIcons.info` | `info` | U+E062 / U+E063 |

Note: Phosphor's duotone `x`, `check`, `plus`, `sign-in` and `sign-out` put their
fill in a rounded square behind the glyph. If that reads too heavy, pass
`secondaryColor: Colors.transparent` or use the plain `Icon(icon.primary)`.

## Adding icons and regenerating the font

1. Find the name at <https://phosphoricons.com> (e.g. `traffic-cone`).
2. **Append** a line `<dartName> <phosphor-name>` to `tool/icons.txt`.
   Code points come from the line order (icon *i* gets U+E000+2i and
   U+E000+2i+1), so never reorder or delete lines.
3. Run `tool/build_font.sh` from this folder. It copies missing SVGs from
   the npm package into `tool/svg/` (`--fetch` re-copies all), installs
   fontTools into a throwaway venv (`$TMPDIR/roadway_icons_venv`, override
   with `ROADWAY_ICONS_VENV`), and writes `fonts/RoadwayIcons.ttf` and
   `lib/src/roadway_icons.g.dart`. The output is byte-for-byte reproducible.
4. Refresh the contact sheet and run the checks:

   ```sh
   fvm flutter test --update-goldens test/contact_sheet_test.dart
   fvm flutter test
   ```

   Open `test/goldens/contact_sheet.png`: the top half is the default look,
   the bottom half paints the fill opaque orange under a black outline so
   misaligned layers stand out.

The builder (`tool/build_font.py`) only accepts filled `<path>` elements:
paths with an `opacity` attribute become the secondary glyph (at full
opacity), the rest become the primary glyph. The 256-unit viewBox is scaled
to a 1024-unit em with ascent 1024 and descent 0, so each glyph fills the
icon's square box exactly as `Icon` lays it out.

## License

Icon artwork: Phosphor Icons, MIT License, Copyright (c) 2023 Phosphor Icons.
See [LICENSE](LICENSE).
