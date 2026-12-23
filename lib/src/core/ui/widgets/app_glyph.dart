import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoIcons;
import 'package:material_ui/material_ui.dart';

/// One icon vocabulary for the app: SF-style glyphs on Apple platforms where
/// Cupertino has one, Material symbols everywhere else.
enum AppGlyph {
  routes(Icons.route_outlined, CupertinoIcons.map),
  lodging(Icons.hotel_outlined, CupertinoIcons.bed_double),
  fuel(Icons.local_gas_station_outlined, null),
  evCharging(Icons.ev_station_outlined, CupertinoIcons.bolt),
  place(Icons.place_outlined, CupertinoIcons.placemark),
  meal(Icons.restaurant_outlined, null),
  destination(Icons.flag_outlined, CupertinoIcons.flag),
  search(Icons.search, CupertinoIcons.search),
  car(Icons.directions_car_outlined, CupertinoIcons.car_detailed),
  gauge(Icons.speed, CupertinoIcons.speedometer),
  wallet(Icons.account_balance_wallet_outlined, CupertinoIcons.creditcard),
  calendar(Icons.calendar_today_outlined, CupertinoIcons.calendar),
  menu(Icons.menu, CupertinoIcons.line_horizontal_3),
  chevron(Icons.chevron_right, CupertinoIcons.chevron_right),
  back(Icons.arrow_back, CupertinoIcons.chevron_left),
  heart(Icons.favorite_border, CupertinoIcons.heart),
  heartFilled(Icons.favorite, CupertinoIcons.heart_fill),
  share(Icons.share_outlined, CupertinoIcons.share),
  clock(Icons.schedule, CupertinoIcons.time);

  const AppGlyph(this.material, this.cupertino);

  final IconData material;
  final IconData? cupertino;

  IconData resolve(TargetPlatform platform) => switch (platform) {
    TargetPlatform.iOS || TargetPlatform.macOS => cupertino ?? material,
    _ => material,
  };
}

class AppGlyphIcon extends StatelessWidget {
  const AppGlyphIcon(
    this.glyph, {
    super.key,
    this.size,
    this.color,
    this.semanticLabel,
  });

  final AppGlyph glyph;
  final double? size;
  final Color? color;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    return Icon(
      glyph.resolve(Theme.of(context).platform),
      size: size,
      color: color,
      semanticLabel: semanticLabel,
    );
  }
}
