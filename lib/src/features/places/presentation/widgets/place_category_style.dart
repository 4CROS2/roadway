import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';

/// How each category looks: its accent from the palette and its two-tone
/// icon. Adding a category means adding it here and in [PlaceCategory].
extension PlaceCategoryStyle on PlaceCategory {
  Color color(RoadwayPalette palette) => switch (this) {
    PlaceCategory.lodging => palette.lodging,
    PlaceCategory.fuel => palette.fuel,
    PlaceCategory.charging => palette.charging,
  };

  AppGlyph get glyph => switch (this) {
    PlaceCategory.lodging => AppGlyph.lodging,
    PlaceCategory.fuel => AppGlyph.fuel,
    PlaceCategory.charging => AppGlyph.evCharging,
  };
}

/// The category's icon on a soft tile of its color.
class PlaceCategoryTile extends StatelessWidget {
  const PlaceCategoryTile({
    super.key,
    required this.category,
    this.size = 44,
    this.selected = false,
  });

  final PlaceCategory category;
  final double size;

  /// Filled with the accent, for the place in focus.
  final bool selected;

  @override
  Widget build(BuildContext context) {
    final Color tone = category.color(context.palette);
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: selected ? tone : tone.withValues(alpha: 0.13),
        borderRadius: BorderRadius.circular(size * 0.3),
      ),
      child: AppGlyphIcon(
        category.glyph,
        size: size * 0.52,
        color: selected ? Colors.white : tone,
        accent: selected
            ? Colors.white.withValues(alpha: 0.45)
            : tone.withValues(alpha: 0.35),
      ),
    );
  }
}

/// "350 m", "2,4 km", "18 km".
String distanceLabel(double meters) {
  if (meters < 1000) return '${(meters / 10).round() * 10} m';
  final double km = meters / 1000;
  return km < 10
      ? '${Formatters.decimal(km)} km'
      : '${Formatters.integer(km)} km';
}

/// "2 km", "25 km" for a radius in metres.
String radiusLabel(int meters) => '${Formatters.integer(meters / 1000)} km';
