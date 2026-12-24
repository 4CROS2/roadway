import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

/// Colors of the driving map. They arrive remotely, like the primary; [light]
/// and [dark] stand in for the ones that do not.
@immutable
class MapColors extends ThemeExtension<MapColors> with Equatable {
  const MapColors({
    required this.route,
    required this.moderateTraffic,
    required this.heavyTraffic,
    required this.severeTraffic,
    required this.sky,
    required this.skyHigh,
    required this.space,
  });

  static const MapColors light = MapColors(
    route: Color(0xFF2458D8),
    moderateTraffic: Color(0xFFD9590C),
    heavyTraffic: Color(0xFFE5342B),
    severeTraffic: Color(0xFF9E1216),
    sky: Color(0xFFE3EDF6),
    skyHigh: Color(0xFF7DB0EA),
    space: Color(0xFF9CC6F2),
  );

  static const MapColors dark = MapColors(
    route: Color(0xFF5B8CFF),
    moderateTraffic: Color(0xFFFF8A45),
    heavyTraffic: Color(0xFFE5342B),
    severeTraffic: Color(0xFF9E1216),
    sky: Color(0xFF1C2740),
    skyHigh: Color(0xFF14203A),
    space: Color(0xFF070C18),
  );

  final Color route;
  final Color moderateTraffic;
  final Color heavyTraffic;
  final Color severeTraffic;

  /// The sky at the horizon, above it, and beyond.
  final Color sky;
  final Color skyHigh;
  final Color space;

  @override
  MapColors copyWith({
    Color? route,
    Color? moderateTraffic,
    Color? heavyTraffic,
    Color? severeTraffic,
    Color? sky,
    Color? skyHigh,
    Color? space,
  }) => MapColors(
    route: route ?? this.route,
    moderateTraffic: moderateTraffic ?? this.moderateTraffic,
    heavyTraffic: heavyTraffic ?? this.heavyTraffic,
    severeTraffic: severeTraffic ?? this.severeTraffic,
    sky: sky ?? this.sky,
    skyHigh: skyHigh ?? this.skyHigh,
    space: space ?? this.space,
  );

  @override
  MapColors lerp(covariant MapColors? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return MapColors(
      route: mix(route, other.route),
      moderateTraffic: mix(moderateTraffic, other.moderateTraffic),
      heavyTraffic: mix(heavyTraffic, other.heavyTraffic),
      severeTraffic: mix(severeTraffic, other.severeTraffic),
      sky: mix(sky, other.sky),
      skyHigh: mix(skyHigh, other.skyHigh),
      space: mix(space, other.space),
    );
  }

  @override
  List<Object?> get props => <Object?>[
    route,
    moderateTraffic,
    heavyTraffic,
    severeTraffic,
    sky,
    skyHigh,
    space,
  ];
}

extension MapColorsContext on BuildContext {
  MapColors get mapColors =>
      Theme.of(this).extension<MapColors>() ?? MapColors.light;
}
