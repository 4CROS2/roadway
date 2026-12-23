import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/weather/domain/entity/weather_now.dart';
import 'package:roadway_icons/roadway_icons.dart';

extension SkyConditionGlyphs on SkyCondition {
  /// The two-tone icon for this sky, by day or by night.
  DuotoneIconData icon({bool day = true}) => switch (this) {
    SkyCondition.clear => day ? RoadwayIcons.sun : RoadwayIcons.moonStars,
    SkyCondition.mostlyClear || SkyCondition.partlyCloudy =>
      day ? RoadwayIcons.cloudSun : RoadwayIcons.cloudMoon,
    SkyCondition.overcast || SkyCondition.unknown => RoadwayIcons.cloud,
    SkyCondition.fog => RoadwayIcons.cloudFog,
    SkyCondition.drizzle ||
    SkyCondition.rain ||
    SkyCondition.heavyRain ||
    SkyCondition.freezingRain => RoadwayIcons.cloudRain,
    SkyCondition.snow || SkyCondition.heavySnow => RoadwayIcons.cloudSnow,
    SkyCondition.thunderstorm => RoadwayIcons.cloudLightning,
  };

  /// The tone of the icon's fill: warm sun, cool rain, pale night.
  Color tint(RoadwayPalette palette, {bool day = true}) => switch (this) {
    SkyCondition.clear ||
    SkyCondition.mostlyClear ||
    SkyCondition.partlyCloudy => day ? palette.places : palette.lodging,
    SkyCondition.drizzle ||
    SkyCondition.rain ||
    SkyCondition.heavyRain ||
    SkyCondition.freezingRain ||
    SkyCondition.snow ||
    SkyCondition.heavySnow => palette.routes,
    SkyCondition.thunderstorm => palette.places,
    SkyCondition.overcast ||
    SkyCondition.fog ||
    SkyCondition.unknown => palette.inkMuted,
  };
}

/// A sky condition as a two-tone icon: outline in ink, fill in its tint.
class SkyIcon extends StatelessWidget {
  const SkyIcon(
    this.condition, {
    super.key,
    this.day = true,
    this.size = 24,
    this.semanticLabel,
  });

  final SkyCondition condition;
  final bool day;
  final double size;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return DuotoneIcon(
      condition.icon(day: day),
      size: size,
      color: palette.ink,
      secondaryColor: condition.tint(palette, day: day).withValues(alpha: 0.55),
      semanticLabel: semanticLabel,
    );
  }
}
