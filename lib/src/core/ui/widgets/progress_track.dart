import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';

/// A point along a [ProgressTrack], at [at] (0..1), drawn as a small dot.
@immutable
final class TrackMark {
  const TrackMark({required this.at, required this.color});

  final double at;
  final Color color;
}

/// A rounded track filled up to [value] (0..1) with a gradient, a knob at the
/// fill's end, an optional tinted [range] band ahead of it and [marks] along it.
/// The fill grows in with [reveal].
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({
    super.key,
    required this.value,
    required this.color,
    this.range,
    this.rangeColor,
    this.marks = const <TrackMark>[],
    this.reveal = const AlwaysStoppedAnimation<double>(1),
    this.height = 10,
  });

  final double value;
  final Color color;

  /// Where the band ahead of the fill ends (0..1), e.g. how far the tank goes.
  final double? range;
  final Color? rangeColor;
  final List<TrackMark> marks;
  final Animation<double> reveal;
  final double height;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final double knob = height + 8;
    return SizedBox(
      height: knob,
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth;
          return AnimatedBuilder(
            animation: reveal,
            builder: (BuildContext context, _) {
              final double shown = value.clamp(0.0, 1.0) * reveal.value;
              final double? band = range?.clamp(0.0, 1.0);
              final double top = (knob - height) / 2;
              return Stack(
                clipBehavior: Clip.none,
                children: <Widget>[
                  Positioned(
                    top: top,
                    left: 0,
                    right: 0,
                    height: height,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.outline,
                        borderRadius: BorderRadius.circular(height),
                      ),
                    ),
                  ),
                  if (band != null && band > shown)
                    Positioned(
                      top: top,
                      left: 0,
                      width: width * (shown + (band - shown) * reveal.value),
                      height: height,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: (rangeColor ?? color).withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(height),
                        ),
                      ),
                    ),
                  Positioned(
                    top: top,
                    left: 0,
                    width: width * shown,
                    height: height,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: <Color>[color.withValues(alpha: 0.65), color],
                        ),
                        borderRadius: BorderRadius.circular(height),
                      ),
                    ),
                  ),
                  for (final TrackMark mark in marks)
                    Positioned(
                      left: width * mark.at.clamp(0.0, 1.0) - height / 2,
                      top: top,
                      width: height,
                      height: height,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: mark.color,
                          shape: BoxShape.circle,
                          border: Border.all(color: palette.surface, width: 2),
                        ),
                      ),
                    ),
                  Positioned(
                    left: width * shown - knob / 2,
                    top: 0,
                    width: knob,
                    height: knob,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.surface,
                        shape: BoxShape.circle,
                        border: Border.all(color: color, width: 4),
                        boxShadow: palette.raised(0.5),
                      ),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }
}
