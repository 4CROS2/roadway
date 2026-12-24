import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';
import 'package:roadway/src/features/places/presentation/widgets/place_category_style.dart';

/// A place in the list: its icon, name, where it is and how far.
class PlaceCard extends StatelessWidget {
  const PlaceCard({
    super.key,
    required this.place,
    required this.onPressed,
    this.selected = false,
  });

  final Place place;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Color tone = place.category.color(palette);
    final String? hours = place.openHours?.summary(DateTime.now());
    final List<String> facts = <String>[
      if (place.distance case final double meters) distanceLabel(meters),
      if (place.brand case final String brand) brand,
      ?hours,
    ];

    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.98,
      semanticLabel: place.name,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.fromLTRB(14, 14, 10, 14),
        decoration: BoxDecoration(
          color: palette.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(
            color: selected ? tone : palette.outline,
            width: selected ? 1.5 : 1,
          ),
          boxShadow: palette.raised(0.5),
        ),
        child: Row(
          children: <Widget>[
            PlaceCategoryTile(category: place.category, selected: selected),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    place.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.titleSmall!.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (place.where.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 2),
                    Text(
                      place.where,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall!.copyWith(color: palette.inkMuted),
                    ),
                  ],
                  if (facts.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 6),
                    Text(
                      facts.join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.labelMedium!.copyWith(
                        color: tone,
                        fontWeight: FontWeight.w600,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 6),
            AppGlyphIcon(
              AppGlyph.chevron,
              size: 18,
              color: palette.inkMuted,
              accent: palette.inkMuted.withValues(alpha: 0.3),
            ),
          ],
        ),
      ),
    );
  }
}

/// A grey stand-in for a card while places load.
class PlaceCardPlaceholder extends StatelessWidget {
  const PlaceCardPlaceholder({super.key});

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final Color block = palette.outline.withValues(alpha: 0.7);
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: block,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: palette.outline),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: block,
              borderRadius: BorderRadius.circular(13),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                bar(160, 14),
                const SizedBox(height: 8),
                bar(220, 10),
                const SizedBox(height: 8),
                bar(90, 10),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
