import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';

/// A surface floating over the map.
class DrivePanel extends StatelessWidget {
  const DrivePanel({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.radius = 24,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: palette.outline, width: 0.5),
        boxShadow: palette.raised(),
      ),
      child: child,
    );
  }
}

/// A figure over what it measures.
class DriveFigure extends StatelessWidget {
  const DriveFigure({
    super.key,
    required this.value,
    required this.label,
    this.tone,
  });

  final String value;
  final String label;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              maxLines: 1,
              style: text.figureLarge.copyWith(color: tone ?? palette.ink),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: text.bodySmall!.copyWith(color: palette.inkMuted),
          ),
        ],
      ),
    );
  }
}
