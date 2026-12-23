import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway_icons/roadway_icons.dart';
import 'package:roadway_native_navigation/roadway_native_navigation.dart';

/// Roadway's own tab bar, used where the native iOS one is not: a bar on the
/// surface with a hairline on top, two-tone icons from Roadway's set that take
/// the accent and lift slightly when selected, and the label always visible.
class RoadwayTabBar extends StatelessWidget {
  const RoadwayTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
    this.icons = const <DuotoneIconData?>[],
  });

  final List<NativeNavigationItem> items;

  /// Two-tone icon per item, by position; items without one use the icon
  /// matching their [NativeNavigationIcon].
  final List<DuotoneIconData?> icons;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.surface,
        border: Border(top: BorderSide(color: palette.outline)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 64,
          child: Row(
            children: <Widget>[
              for (int i = 0; i < items.length; i++)
                Expanded(
                  child: _Tab(
                    item: items[i],
                    icon: i < icons.length ? icons[i] : null,
                    selected: i == selectedIndex,
                    onPressed: () {
                      if (i != selectedIndex) onSelected(i);
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({
    required this.item,
    required this.selected,
    required this.onPressed,
    this.icon,
  });

  final NativeNavigationItem item;
  final DuotoneIconData? icon;
  final bool selected;
  final VoidCallback onPressed;

  static const Duration _duration = Duration(milliseconds: 240);

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final Color color = selected ? palette.routes : palette.inkMuted;
    return Semantics(
      selected: selected,
      child: Pressable(
        onPressed: onPressed,
        pressedScale: 0.9,
        semanticLabel: item.label,
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            AnimatedScale(
              scale: selected ? 1.08 : 1,
              duration: _duration,
              curve: Curves.easeOutBack,
              child: AnimatedSwitcher(
                duration: _duration,
                transitionBuilder: (
                  Widget child,
                  Animation<double> animation,
                ) => FadeTransition(opacity: animation, child: child),
                child: KeyedSubtree(
                  key: ValueKey<bool>(selected),
                  child: _icon(palette, color),
                ),
              ),
            ),
            const SizedBox(height: 4),
            AnimatedDefaultTextStyle(
              duration: _duration,
              style: context.textTheme.labelSmall!.copyWith(
                color: color,
                fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                letterSpacing: 0.1,
              ),
              child: Text(item.label, maxLines: 1),
            ),
          ],
        ),
      ),
    );
  }

  Widget _icon(RoadwayPalette palette, Color color) {
    final DuotoneIconData glyph =
        icon ??
        switch (item.icon ?? NativeNavigationIcon.home) {
          NativeNavigationIcon.home => RoadwayIcons.house,
          NativeNavigationIcon.search => RoadwayIcons.search,
          NativeNavigationIcon.favorites => RoadwayIcons.star,
          NativeNavigationIcon.profile => RoadwayIcons.user,
          NativeNavigationIcon.add => RoadwayIcons.plus,
          NativeNavigationIcon.chart => RoadwayIcons.gauge,
          NativeNavigationIcon.group => RoadwayIcons.userCircle,
        };
    return DuotoneIcon(
      glyph,
      size: 25,
      color: color,
      // The fill carries the accent when selected; at rest it is a faint
      // shade of the outline.
      secondaryColor: selected
          ? palette.routes.withValues(alpha: 0.35)
          : palette.inkMuted.withValues(alpha: 0.16),
    );
  }
}
