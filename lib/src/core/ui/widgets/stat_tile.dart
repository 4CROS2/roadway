import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';

/// A figure the traveller decides on: a tinted glyph, the value with its unit
/// and what it measures. The label never repeats the unit.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.glyph,
    required this.color,
    required this.value,
    required this.label,
    this.unit,
  });

  final AppGlyph glyph;
  final Color color;
  final String value;
  final String? unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Semantics(
      label: '$label: $value ${unit ?? ''}',
      excludeSemantics: true,
      child: Row(
        children: <Widget>[
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              borderRadius: BorderRadius.circular(11),
            ),
            child: AppGlyphIcon(glyph, size: 19, color: color),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  label,
                  style: text.labelSmall!.copyWith(color: palette.inkMuted),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                Text.rich(
                  TextSpan(
                    text: value,
                    style: text.figure.copyWith(color: palette.ink),
                    children: <InlineSpan>[
                      if (unit case final String u)
                        TextSpan(
                          text: ' $u',
                          style: text.unit.copyWith(color: palette.inkMuted),
                        ),
                    ],
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
