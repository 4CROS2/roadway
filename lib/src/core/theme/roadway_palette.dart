import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart';

/// Colors and depth of the Roadway world. Interactive tint stays on
/// [ColorScheme.primary], which can arrive remotely.
@immutable
class RoadwayPalette extends ThemeExtension<RoadwayPalette> {
  const RoadwayPalette({
    required this.background,
    required this.surface,
    required this.ink,
    required this.inkMuted,
    required this.outline,
    required this.shadow,
    required this.glass,
    required this.terrainLow,
    required this.terrainHigh,
    required this.routes,
    required this.lodging,
    required this.fuel,
    required this.charging,
    required this.places,
    required this.elevation,
  });

  /// Daylight without glare: a soft grey-blue canvas instead of pure white,
  /// with white cards that lift off it. Accents are a step deeper than in
  /// the dark rendition so they hold contrast on light surfaces.
  static const RoadwayPalette light = RoadwayPalette(
    background: Color(0xFFF3F4F7),
    surface: Color(0xFFFFFFFF),
    ink: Color(0xFF1A1D23),
    inkMuted: Color(0xFF5C6370),
    outline: Color(0xFFDFE2E8),
    shadow: Color(0xFF1A2333),
    glass: Color(0xFF141C28),
    terrainLow: Color(0xFFDCE8D2),
    terrainHigh: Color(0xFFC9D3B4),
    routes: Color(0xFF2458D8),
    lodging: Color(0xFF6A3FE0),
    fuel: Color(0xFFD9590C),
    charging: Color(0xFF0E8A45),
    places: Color(0xFFB87D00),
    elevation: 1,
  );

  /// The default rendition. A deep blue-grey instead of black, and ink just
  /// short of white, so text does not glow against the background.
  static const RoadwayPalette dark = RoadwayPalette(
    background: Color(0xFF12161D),
    surface: Color(0xFF1B2029),
    ink: Color(0xFFE8EBF0),
    inkMuted: Color(0xFF9AA3B2),
    outline: Color(0xFF2B323E),
    shadow: Color(0xFF000000),
    glass: Color(0xFF070A10),
    terrainLow: Color(0xFF17201A),
    terrainHigh: Color(0xFF232D22),
    routes: Color(0xFF5B8CFF),
    lodging: Color(0xFF9D7BFF),
    fuel: Color(0xFFFF8A45),
    charging: Color(0xFF2CC46B),
    places: Color(0xFFFFC233),
    elevation: 1.6,
  );

  final Color background;
  final Color surface;
  final Color ink;
  final Color inkMuted;
  final Color outline;
  final Color shadow;
  final Color glass;
  final Color terrainLow;
  final Color terrainHigh;
  final Color routes;
  final Color lodging;
  final Color fuel;
  final Color charging;
  final Color places;

  /// Multiplies shadow opacity; dark surfaces need more to separate.
  final double elevation;

  /// Two-layer soft shadow: a tight contact shadow and a wide ambient one.
  List<BoxShadow> raised([double level = 1]) => <BoxShadow>[
    BoxShadow(
      color: shadow.withValues(alpha: 0.05 * elevation * level),
      offset: Offset(0, 1.5 * level),
      blurRadius: 3 * level,
    ),
    BoxShadow(
      color: shadow.withValues(alpha: 0.09 * elevation * level),
      offset: Offset(0, 12 * level),
      blurRadius: 32 * level,
      spreadRadius: -6,
    ),
  ];

  @override
  RoadwayPalette copyWith({
    Color? background,
    Color? surface,
    Color? ink,
    Color? inkMuted,
    Color? outline,
    Color? shadow,
    Color? glass,
    Color? terrainLow,
    Color? terrainHigh,
    Color? routes,
    Color? lodging,
    Color? fuel,
    Color? charging,
    Color? places,
    double? elevation,
  }) {
    return RoadwayPalette(
      background: background ?? this.background,
      surface: surface ?? this.surface,
      ink: ink ?? this.ink,
      inkMuted: inkMuted ?? this.inkMuted,
      outline: outline ?? this.outline,
      shadow: shadow ?? this.shadow,
      glass: glass ?? this.glass,
      terrainLow: terrainLow ?? this.terrainLow,
      terrainHigh: terrainHigh ?? this.terrainHigh,
      routes: routes ?? this.routes,
      lodging: lodging ?? this.lodging,
      fuel: fuel ?? this.fuel,
      charging: charging ?? this.charging,
      places: places ?? this.places,
      elevation: elevation ?? this.elevation,
    );
  }

  @override
  RoadwayPalette lerp(covariant RoadwayPalette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return RoadwayPalette(
      background: mix(background, other.background),
      surface: mix(surface, other.surface),
      ink: mix(ink, other.ink),
      inkMuted: mix(inkMuted, other.inkMuted),
      outline: mix(outline, other.outline),
      shadow: mix(shadow, other.shadow),
      glass: mix(glass, other.glass),
      terrainLow: mix(terrainLow, other.terrainLow),
      terrainHigh: mix(terrainHigh, other.terrainHigh),
      routes: mix(routes, other.routes),
      lodging: mix(lodging, other.lodging),
      fuel: mix(fuel, other.fuel),
      charging: mix(charging, other.charging),
      places: mix(places, other.places),
      elevation: lerpDouble(elevation, other.elevation, t)!,
    );
  }
}

extension RoadwayThemeContext on BuildContext {
  RoadwayPalette get palette =>
      Theme.of(this).extension<RoadwayPalette>() ?? RoadwayPalette.light;

  TextTheme get textTheme => Theme.of(this).textTheme;
}

/// Text styles on top of the theme's type scale, so they follow the system
/// text size. Figures are tabular so updating values do not jitter.
extension RoadwayTextTheme on TextTheme {
  static const List<FontFeature> _tabular = <FontFeature>[
    FontFeature.tabularFigures(),
  ];

  TextStyle get display => headlineLarge!.copyWith(
    fontWeight: FontWeight.w700,
    letterSpacing: -1.0,
    height: 1.05,
  );

  TextStyle get figureLarge => headlineSmall!.copyWith(
    fontWeight: FontWeight.w700,
    letterSpacing: -0.6,
    height: 1.05,
    fontFeatures: _tabular,
  );

  TextStyle get figure => titleMedium!.copyWith(
    fontWeight: FontWeight.w600,
    height: 1.1,
    fontFeatures: _tabular,
  );

  TextStyle get unit => labelSmall!.copyWith(
    fontWeight: FontWeight.w500,
    letterSpacing: 0.1,
    fontFeatures: _tabular,
  );

  TextStyle get wordmark =>
      titleMedium!.copyWith(fontWeight: FontWeight.w800, letterSpacing: 2.4);
}
