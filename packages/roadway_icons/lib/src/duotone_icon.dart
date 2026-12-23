part of '../roadway_icons.dart';

/// Default opacity of the fill layer relative to the primary color.
const double kDuotoneSecondaryOpacity = 0.25;

/// A two-tone icon: the fill glyph painted under the outline glyph.
///
/// Behaves like [Icon]: size, color, opacity and shadows come from the
/// ambient [IconTheme] when not given, and it occupies a `size` x `size`
/// square. Both layers are laid out by identical [Icon] widgets, so they
/// line up exactly at any size.
class DuotoneIcon extends StatelessWidget {
  /// Creates a duotone icon.
  const DuotoneIcon(
    this.icon, {
    super.key,
    this.size,
    this.color,
    this.secondaryColor,
    this.semanticLabel,
    this.textDirection,
    this.shadows,
  });

  /// The icon to draw. Null draws an empty `size` x `size` box.
  final DuotoneIconData? icon;

  /// Icon size in logical pixels. Defaults to the [IconTheme] size.
  final double? size;

  /// Color of the outline. Defaults to the [IconTheme] color.
  final Color? color;

  /// Color of the fill layer. Defaults to [color] at
  /// [kDuotoneSecondaryOpacity] of its alpha.
  final Color? secondaryColor;

  /// Accessibility label announced by screen readers.
  final String? semanticLabel;

  /// Text direction used to render the glyphs. Defaults to the ambient
  /// [Directionality].
  final TextDirection? textDirection;

  /// Shadows painted under the outline only.
  final List<Shadow>? shadows;

  @override
  Widget build(BuildContext context) {
    final iconTheme = IconTheme.of(context);
    final iconSize = size ?? iconTheme.size ?? 24.0;
    final icon = this.icon;
    if (icon == null) {
      return Semantics(
        label: semanticLabel,
        child: SizedBox(width: iconSize, height: iconSize),
      );
    }

    // IconTheme.opacity is applied to both layers by the inner [Icon]s,
    // exactly as a plain [Icon] would.
    final resolvedPrimary = color ?? iconTheme.color ?? const Color(0xFF000000);
    final resolvedSecondary =
        secondaryColor ??
        resolvedPrimary.withValues(
          alpha: resolvedPrimary.a * kDuotoneSecondaryOpacity,
        );

    return Semantics(
      label: semanticLabel,
      child: ExcludeSemantics(
        child: SizedBox(
          width: iconSize,
          height: iconSize,
          child: Stack(
            fit: StackFit.expand,
            children: [
              Icon(
                icon.secondary,
                size: iconSize,
                color: resolvedSecondary,
                textDirection: textDirection,
                shadows: const [],
              ),
              Icon(
                icon.primary,
                size: iconSize,
                color: resolvedPrimary,
                textDirection: textDirection,
                shadows: shadows,
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void debugFillProperties(DiagnosticPropertiesBuilder properties) {
    super.debugFillProperties(properties);
    properties
      ..add(DiagnosticsProperty<DuotoneIconData>('icon', icon))
      ..add(DoubleProperty('size', size, defaultValue: null))
      ..add(ColorProperty('color', color, defaultValue: null))
      ..add(ColorProperty('secondaryColor', secondaryColor, defaultValue: null))
      ..add(StringProperty('semanticLabel', semanticLabel, defaultValue: null));
  }
}
