import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/photo.dart';

/// A [Photo] that fills its box: its dominant color first, then the image
/// fading in at the resolution the box needs. Wrap it in a [Hero] with
/// [heroTag] to carry it between screens.
class NetworkPhoto extends StatelessWidget {
  const NetworkPhoto({
    super.key,
    required this.photo,
    this.aspectRatio,
    this.borderRadius = BorderRadius.zero,
    this.heroTag,
    this.semanticLabel,
  });

  final Photo photo;

  /// Width / height to crop to; null fills whatever box it is given.
  final double? aspectRatio;
  final BorderRadius borderRadius;
  final Object? heroTag;
  final String? semanticLabel;

  /// Requests snap to these widths so screens share cached images.
  static const List<int> _widths = <int>[400, 800, 1200, 1600];

  @override
  Widget build(BuildContext context) {
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    Widget image = LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double needed =
            (constraints.hasBoundedWidth ? constraints.maxWidth : 400) * ratio;
        final int width = _widths.firstWhere(
          (int w) => w >= needed,
          orElse: () => _widths.last,
        );
        return ColoredBox(
          color: Color(photo.placeholderArgb),
          child: Image.network(
            photo.sized(width, aspectRatio: aspectRatio).toString(),
            fit: BoxFit.cover,
            width: double.infinity,
            height: double.infinity,
            semanticLabel: semanticLabel,
            excludeFromSemantics: semanticLabel == null,
            gaplessPlayback: true,
            frameBuilder:
                (
                  BuildContext context,
                  Widget child,
                  int? frame,
                  bool wasSynchronouslyLoaded,
                ) {
                  if (wasSynchronouslyLoaded) return child;
                  return AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: const Duration(milliseconds: 420),
                    curve: Curves.easeOutCubic,
                    child: child,
                  );
                },
            errorBuilder: (_, _, _) => const SizedBox.expand(),
          ),
        );
      },
    );
    image = ClipRRect(borderRadius: borderRadius, child: image);
    if (aspectRatio != null) {
      image = AspectRatio(aspectRatio: aspectRatio!, child: image);
    }
    if (heroTag != null) {
      image = Hero(
        tag: heroTag!,
        // While flying, round the corners from the card's radius to the
        // destination's.
        flightShuttleBuilder:
            (
              BuildContext flightContext,
              Animation<double> animation,
              HeroFlightDirection direction,
              BuildContext fromContext,
              BuildContext toContext,
            ) {
              final Hero toHero = toContext.widget as Hero;
              return AnimatedBuilder(
                animation: animation,
                builder: (BuildContext context, Widget? child) => ClipRRect(
                  borderRadius: BorderRadius.lerp(
                    borderRadius,
                    BorderRadius.zero,
                    animation.value,
                  )!,
                  child: child,
                ),
                child: toHero.child,
              );
            },
        child: image,
      );
    }
    return image;
  }
}
