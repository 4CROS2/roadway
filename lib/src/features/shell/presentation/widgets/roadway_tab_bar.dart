import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway_native_navigation/roadway_native_navigation.dart';

/// Roadway's own tab bar, used where the native iOS one is not: a white bar
/// with a hairline on top, outlined icons that fill in and lift slightly when
/// selected, and the label always visible.
class RoadwayTabBar extends StatelessWidget {
  const RoadwayTabBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<NativeNavigationItem> items;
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
  });

  final NativeNavigationItem item;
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
                  child: _icon(color),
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

  Widget _icon(Color color) {
    final String? asset = item.iconAsset;
    if (asset != null) {
      return ImageIcon(AssetImage(asset), size: 24, color: color);
    }
    final NativeNavigationIcon icon = item.icon ?? NativeNavigationIcon.home;
    final (IconData outlined, IconData filled) = switch (icon) {
      NativeNavigationIcon.home => (Icons.home_outlined, Icons.home_rounded),
      NativeNavigationIcon.search => (Icons.search, Icons.search),
      NativeNavigationIcon.favorites => (
        Icons.star_border_rounded,
        Icons.star_rounded,
      ),
      NativeNavigationIcon.profile => (
        Icons.person_outline_rounded,
        Icons.person_rounded,
      ),
      NativeNavigationIcon.add => (Icons.add_circle_outline, Icons.add_circle),
      NativeNavigationIcon.chart => (
        Icons.bar_chart_outlined,
        Icons.bar_chart_rounded,
      ),
      NativeNavigationIcon.group => (Icons.group_outlined, Icons.group_rounded),
    };
    return Icon(selected ? filled : outlined, size: 24, color: color);
  }
}
