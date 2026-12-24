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

### Animated selection

`AnimatedDuotoneIcon` animates an icon in and out of a selected state, for tab
bars, toggles and chips: selecting pours the fill in from the centre, tints both
layers and gives the icon a short pop; deselecting drains it back. It changes at
once when the platform asks for reduced motion.

```dart
AnimatedDuotoneIcon(
  RoadwayIcons.house,
  selected: index == 0,
  color: muted,
  selectedColor: accent,
  selectedSecondaryColor: accent.withValues(alpha: 0.35),
)
```

## Icons

Outlines follow a stroke-rounded style (1.5 stroke on a 24 grid, round caps
and joins), converted to filled glyphs at build time. The fill layer is
Roadway's own: it is built from the closed shapes named in `tool/icons.txt`.
`stock/<Name>` comes from the base set the build downloads (see
[License](#license)); `custom/<file>` is drawn by hand in `tool/custom/`.

| Dart name | Source | Fill layer | Code points (primary / secondary) |
| --- | --- | --- | --- |
| `RoadwayIcons.house` | `stock/Home03Icon` | `0,-1` | U+E000 / U+E001 |
| `RoadwayIcons.search` | `stock/Search01Icon` | `1` | U+E002 / U+E003 |
| `RoadwayIcons.star` | `stock/StarIcon` | `0` | U+E004 / U+E005 |
| `RoadwayIcons.heart` | `stock/FavouriteIcon` | `0` | U+E006 / U+E007 |
| `RoadwayIcons.user` | `stock/UserIcon` | `0,1` | U+E008 / U+E009 |
| `RoadwayIcons.userCircle` | `stock/UserCircleIcon` | `2` | U+E00A / U+E00B |
| `RoadwayIcons.route` | `stock/Route01Icon` | `0,1` | U+E00C / U+E00D |
| `RoadwayIcons.map` | `stock/MapsIcon` | `0` | U+E00E / U+E00F |
| `RoadwayIcons.bed` | `stock/BedDoubleIcon` | `4` | U+E010 / U+E011 |
| `RoadwayIcons.gasPump` | `custom/gas-pump` | `1[0,0,24,10]` | U+E012 / U+E013 |
| `RoadwayIcons.lightning` | `stock/FlashIcon` | `0` | U+E014 / U+E015 |
| `RoadwayIcons.chargingStation` | `stock/EvChargerIcon` | `1` | U+E016 / U+E017 |
| `RoadwayIcons.mapPin` | `stock/Location01Icon` | `0,-1` | U+E018 / U+E019 |
| `RoadwayIcons.car` | `stock/Car05Icon` | `0` | U+E01A / U+E01B |
| `RoadwayIcons.carProfile` | `stock/Car03Icon` | `@car-profile-fill,-0,-1` | U+E01C / U+E01D |
| `RoadwayIcons.gauge` | `stock/DashboardSpeed01Icon` | `2` | U+E01E / U+E01F |
| `RoadwayIcons.wallet` | `stock/Wallet01Icon` | `1,-0` | U+E020 / U+E021 |
| `RoadwayIcons.calendar` | `stock/Calendar04Icon` | `1[0,0,24,10]` | U+E022 / U+E023 |
| `RoadwayIcons.clock` | `stock/Clock01Icon` | `0` | U+E024 / U+E025 |
| `RoadwayIcons.share` | `stock/Share08Icon` | `0,1,2` | U+E026 / U+E027 |
| `RoadwayIcons.export` | `stock/Share03Icon` | `1` | U+E028 / U+E029 |
| `RoadwayIcons.arrowLeft` | `stock/ArrowLeft02Icon` | `—` | U+E02A / U+E02B |
| `RoadwayIcons.caretRight` | `stock/ArrowRight01Icon` | `—` | U+E02C / U+E02D |
| `RoadwayIcons.caretLeft` | `stock/ArrowLeft01Icon` | `—` | U+E02E / U+E02F |
| `RoadwayIcons.close` | `stock/Cancel01Icon` | `—` | U+E030 / U+E031 |
| `RoadwayIcons.check` | `stock/Tick02Icon` | `—` | U+E032 / U+E033 |
| `RoadwayIcons.plus` | `stock/Add01Icon` | `—` | U+E034 / U+E035 |
| `RoadwayIcons.signIn` | `stock/Login01Icon` | `0` | U+E036 / U+E037 |
| `RoadwayIcons.signOut` | `stock/Logout01Icon` | `0` | U+E038 / U+E039 |
| `RoadwayIcons.envelope` | `stock/Mail01Icon` | `1` | U+E03A / U+E03B |
| `RoadwayIcons.lock` | `stock/SquareLock01Icon` | `2` | U+E03C / U+E03D |
| `RoadwayIcons.eye` | `stock/ViewIcon` | `0` | U+E03E / U+E03F |
| `RoadwayIcons.eyeSlash` | `stock/ViewOffSlashIcon` | `@eye-fill,-@slash-gap` | U+E040 / U+E041 |
| `RoadwayIcons.appleLogo` | `stock/AppleIcon` | `0,1` | U+E042 / U+E043 |
| `RoadwayIcons.googleLogo` | `stock/GoogleIcon` | `0` | U+E044 / U+E045 |
| `RoadwayIcons.steeringWheel` | `stock/SteeringIcon` | `0` | U+E046 / U+E047 |
| `RoadwayIcons.palette` | `stock/PaintBoardIcon` | `0` | U+E048 / U+E049 |
| `RoadwayIcons.coffee` | `stock/Coffee02Icon` | `1` | U+E04A / U+E04B |
| `RoadwayIcons.gear` | `stock/Settings01Icon` | `0,-1` | U+E04C / U+E04D |
| `RoadwayIcons.bell` | `stock/Notification01Icon` | `1` | U+E04E / U+E04F |
| `RoadwayIcons.flag` | `stock/Flag02Icon` | `1` | U+E050 / U+E051 |
| `RoadwayIcons.forkKnife` | `stock/Restaurant02Icon` | `4` | U+E052 / U+E053 |
| `RoadwayIcons.navigationArrow` | `stock/Navigation03Icon` | `0` | U+E054 / U+E055 |
| `RoadwayIcons.crosshair` | `stock/CrosshairIcon` | `0` | U+E056 / U+E057 |
| `RoadwayIcons.compass` | `stock/Navigation05Icon` | `0` | U+E058 / U+E059 |
| `RoadwayIcons.mountains` | `stock/MountainIcon` | `0,1` | U+E05A / U+E05B |
| `RoadwayIcons.sun` | `stock/Sun03Icon` | `0` | U+E05C / U+E05D |
| `RoadwayIcons.moon` | `stock/Moon02Icon` | `0` | U+E05E / U+E05F |
| `RoadwayIcons.warningCircle` | `stock/AlertCircleIcon` | `0` | U+E060 / U+E061 |
| `RoadwayIcons.info` | `stock/InformationCircleIcon` | `0` | U+E062 / U+E063 |
| `RoadwayIcons.moonStars` | `stock/MoonStarIcon` | `0,1` | U+E064 / U+E065 |
| `RoadwayIcons.cloud` | `stock/CloudIcon` | `0` | U+E066 / U+E067 |
| `RoadwayIcons.cloudSun` | `stock/SunCloud02Icon` | `0` | U+E068 / U+E069 |
| `RoadwayIcons.cloudMoon` | `stock/MoonCloudIcon` | `0` | U+E06A / U+E06B |
| `RoadwayIcons.cloudRain` | `stock/CloudAngledRainIcon` | `@cloud-rain-fill` | U+E06C / U+E06D |
| `RoadwayIcons.cloudLightning` | `stock/CloudAngledZapIcon` | `@cloud-zap-fill` | U+E06E / U+E06F |
| `RoadwayIcons.cloudSnow` | `stock/CloudSnowIcon` | `@cloud-snow-fill` | U+E070 / U+E071 |
| `RoadwayIcons.cloudFog` | `stock/CloudFogIcon` | `@cloud-fog-fill` | U+E072 / U+E073 |
| `RoadwayIcons.drop` | `stock/DropletIcon` | `0` | U+E074 / U+E075 |
| `RoadwayIcons.wind` | `stock/FastWindIcon` | `—` | U+E076 / U+E077 |
| `RoadwayIcons.thermometer` | `stock/TemperatureIcon` | `0` | U+E078 / U+E079 |
| `RoadwayIcons.images` | `stock/ImagesIcon` | `3` | U+E07A / U+E07B |
| `RoadwayIcons.circleHalf` | `custom/circle-half` | `0[12,0,24,24]` | U+E07C / U+E07D |

Arrows, carets, `close`, `check`, `plus` and `wind` have no fill layer (their
secondary glyph is empty), so they read as plain outlines.

## Adding icons and regenerating the font

1. Pick a base icon (its export name, e.g. `TrafficLightIcon`) or draw one in
   `tool/custom/<file>.svg` (viewBox `0 0 24 24`, flat `<path>`, `<circle>`,
   `<ellipse>`, `<rect>` or `<line>` elements, 1.5 stroke, round caps and
   joins).
2. **Append** a line `<dartName> stock/<Name>` or `<dartName> custom/<file>`
   to `tool/icons.txt`, plus `fill=<terms>` for the fill layer:
   comma-separated element indices (document order, from 0) whose shape is
   filled with every subpath closed, or `@<file>` for shapes drawn in
   `tool/custom/<file>.svg`. A leading `-` subtracts a term and a trailing
   `[x0,y0,x1,y1]` clips it to a rectangle (e.g. `1[0,0,24,10]` fills only
   the top of element 1). The outline is always cut out of the fill, so the
   two layers never overlap. Code points come from the line order (icon *i*
   gets U+E000+2i and U+E000+2i+1), so never reorder or delete lines.
3. Run `tool/build_font.sh` from this folder. It downloads the base SVGs it
   is missing into `tool/svg/` (not versioned; `--fetch` re-downloads all),
   installs fontTools and skia-pathops into a throwaway venv
   (`$TMPDIR/roadway_icons_venv`, override with `ROADWAY_ICONS_VENV`), turns
   strokes into outlines, and writes `fonts/RoadwayIcons.ttf` and
   `lib/src/roadway_icons.g.dart`. The output is byte-for-byte reproducible.
4. Refresh the contact sheet and run the checks:

   ```sh
   fvm flutter test --update-goldens test/contact_sheet_test.dart
   fvm flutter test
   ```

   Open `test/goldens/contact_sheet.png`: the top half is the default look,
   the bottom half paints the fill opaque orange under a black outline so
   misaligned layers stand out. Zoom in: small fills are easy to miss at 1x.

The 24-unit grid is scaled to a 1024-unit em with ascent 1024 and descent 0,
so each glyph fills the icon's square box exactly as `Icon` lays it out.

## License

The outlines are derived from the free icon set `@hugeicons/core-free-icons`
4.5.1, MIT License, Copyright (c) 2025 Hugeicons. The fill layers,
`tool/custom/circle-half.svg` and the tooling are Roadway's. See
[LICENSE](LICENSE); keep that notice with the font.
