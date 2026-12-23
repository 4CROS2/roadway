part of '../roadway_icons.dart';

/// The two glyphs of a duotone icon in the `RoadwayIcons` font.
///
/// [secondary] is the fill layer drawn underneath [primary] (the outline).
/// Both are `const` [IconData] so Flutter's icon tree shaking keeps working.
@immutable
final class DuotoneIconData {
  /// Creates a duotone icon from its outline and fill glyphs.
  const DuotoneIconData(this.primary, this.secondary);

  /// Outline glyph. Usable on its own in a plain [Icon].
  final IconData primary;

  /// Fill glyph, painted below [primary] with a softer color.
  final IconData secondary;

  @override
  bool operator ==(Object other) =>
      other is DuotoneIconData &&
      other.primary == primary &&
      other.secondary == secondary;

  @override
  int get hashCode => Object.hash(primary, secondary);

  @override
  String toString() =>
      'DuotoneIconData(U+${primary.codePoint.toRadixString(16).toUpperCase()}, '
      'U+${secondary.codePoint.toRadixString(16).toUpperCase()})';
}
