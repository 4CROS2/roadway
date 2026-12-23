import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// One icon vocabulary for the app: Roadway's two-tone icons, and for the
/// few it lacks, SF-style glyphs on Apple platforms and Material elsewhere.
enum AppGlyph {
  routes(Icons.route_outlined, CupertinoIcons.map, RoadwayIcons.route),
  lodging(Icons.hotel_outlined, CupertinoIcons.bed_double, RoadwayIcons.bed),
  fuel(Icons.local_gas_station_outlined, null, RoadwayIcons.gasPump),
  evCharging(
    Icons.ev_station_outlined,
    CupertinoIcons.bolt,
    RoadwayIcons.chargingStation,
  ),
  place(Icons.place_outlined, CupertinoIcons.placemark, RoadwayIcons.mapPin),
  meal(Icons.restaurant_outlined, null, RoadwayIcons.forkKnife),
  destination(Icons.flag_outlined, CupertinoIcons.flag, RoadwayIcons.flag),
  search(Icons.search, CupertinoIcons.search, RoadwayIcons.search),
  car(
    Icons.directions_car_outlined,
    CupertinoIcons.car_detailed,
    RoadwayIcons.car,
  ),
  gauge(Icons.speed, CupertinoIcons.speedometer, RoadwayIcons.gauge),
  wallet(
    Icons.account_balance_wallet_outlined,
    CupertinoIcons.creditcard,
    RoadwayIcons.wallet,
  ),
  calendar(
    Icons.calendar_today_outlined,
    CupertinoIcons.calendar,
    RoadwayIcons.calendar,
  ),
  menu(Icons.menu, CupertinoIcons.line_horizontal_3, null),
  chevron(
    Icons.chevron_right,
    CupertinoIcons.chevron_right,
    RoadwayIcons.caretRight,
  ),
  back(Icons.arrow_back, CupertinoIcons.chevron_left, RoadwayIcons.arrowLeft),
  heart(Icons.favorite_border, CupertinoIcons.heart, RoadwayIcons.heart),
  heartFilled(Icons.favorite, CupertinoIcons.heart_fill, RoadwayIcons.heart),
  share(Icons.share_outlined, CupertinoIcons.share, RoadwayIcons.export),
  clock(Icons.schedule, CupertinoIcons.time, RoadwayIcons.clock);

  const AppGlyph(this.material, this.cupertino, this.duotone);

  final IconData material;
  final IconData? cupertino;

  /// Roadway's own two-tone icon, when the set has one.
  final DuotoneIconData? duotone;

  IconData resolve(TargetPlatform platform) => switch (platform) {
    TargetPlatform.iOS || TargetPlatform.macOS => cupertino ?? material,
    _ => material,
  };
}

/// An [AppGlyph]: the outline in [color], the fill in [accent] (by default a
/// faint shade of [color]).
class AppGlyphIcon extends StatelessWidget {
  const AppGlyphIcon(
    this.glyph, {
    super.key,
    this.size,
    this.color,
    this.accent,
    this.semanticLabel,
  });

  final AppGlyph glyph;
  final double? size;
  final Color? color;

  /// Color of the two-tone fill.
  final Color? accent;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final DuotoneIconData? duotone = glyph.duotone;
    if (duotone != null) {
      return DuotoneIcon(
        duotone,
        size: size,
        color: color,
        secondaryColor: glyph == AppGlyph.heartFilled
            ? (accent ?? color)
            : accent,
        semanticLabel: semanticLabel,
      );
    }
    return Icon(
      glyph.resolve(Theme.of(context).platform),
      size: size,
      color: color,
      semanticLabel: semanticLabel,
    );
  }
}
