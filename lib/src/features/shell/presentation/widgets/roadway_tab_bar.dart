import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway_icons/roadway_icons.dart';
import 'package:roadway_native_navigation/roadway_native_navigation.dart';

/// Roadway's own tab bar, used where the native iOS one is not: a frosted
/// capsule that floats over the content, clear of the screen edges and the
/// gesture area. A soft accent pill slides under the selected tab, whose
/// two-tone icon pours its fill in; labels stay visible.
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

  /// Height of the capsule itself.
  static const double height = 64;

  /// Gap between the capsule and the screen's sides.
  static const double sideMargin = 18;

  /// Gap between the capsule and the bottom edge (or the gesture area above
  /// it), and never less than [minBottomMargin] from the edge.
  static const double bottomGap = 8;
  static const double minBottomMargin = 16;

  /// Widest the capsule grows on large screens.
  static const double maxWidth = 520;

  /// Space the floating bar takes from the bottom of the screen, given the
  /// system's bottom inset: capsule plus its margin. With `extendBody` the
  /// scaffold hands this to the body as `MediaQuery.padding.bottom`.
  static double extentFor(double systemInset) =>
      height + bottomMarginFor(systemInset);

  static double bottomMarginFor(double systemInset) =>
      math.max(systemInset + bottomGap, minBottomMargin);

  static const Key indicatorKey = Key('roadway-tab-bar-indicator');

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final double inset = MediaQuery.paddingOf(context).bottom;
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    final BorderRadius radius = BorderRadius.circular(height / 2);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        sideMargin,
        0,
        sideMargin,
        bottomMarginFor(inset),
      ),
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: maxWidth),
          child: DecoratedBox(
            // The shadow sits outside the clip so the blur does not cut it.
            decoration: BoxDecoration(
              borderRadius: radius,
              boxShadow: palette.raised(dark ? 1 : 1.2),
            ),
            child: ClipRRect(
              borderRadius: radius,
              child: BackdropFilter(
                filter: ui.ImageFilter.blur(sigmaX: 24, sigmaY: 24),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.surface.withValues(
                      alpha: dark ? 0.78 : 0.82,
                    ),
                    borderRadius: radius,
                    border: Border.all(
                      color: dark
                          ? palette.ink.withValues(alpha: 0.08)
                          : palette.outline.withValues(alpha: 0.9),
                      width: 0.8,
                    ),
                  ),
                  child: SizedBox(
                    height: height,
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.2,
                      child: _Tabs(
                        items: items,
                        icons: icons,
                        selectedIndex: selectedIndex,
                        onSelected: onSelected,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Tabs extends StatelessWidget {
  const _Tabs({
    required this.items,
    required this.icons,
    required this.selectedIndex,
    required this.onSelected,
  });

  final List<NativeNavigationItem> items;
  final List<DuotoneIconData?> icons;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// Inner padding between the capsule's edge and the tabs.
  static const double _inset = 6;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final bool still = MediaQuery.disableAnimationsOf(context);
    return Padding(
      padding: const EdgeInsets.all(_inset),
      child: LayoutBuilder(
        builder: (BuildContext context, BoxConstraints constraints) {
          final double width = constraints.maxWidth / items.length;
          final int selected = selectedIndex.clamp(0, items.length - 1);
          return Stack(
            children: <Widget>[
              AnimatedPositioned(
                key: RoadwayTabBar.indicatorKey,
                duration: still
                    ? Duration.zero
                    : const Duration(milliseconds: 380),
                curve: Curves.easeOutQuart,
                left: selected * width,
                top: 0,
                bottom: 0,
                width: width,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.routes.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(
                      RoadwayTabBar.height / 2 - _inset,
                    ),
                  ),
                ),
              ),
              Row(
                children: <Widget>[
                  for (int i = 0; i < items.length; i++)
                    Expanded(
                      child: _Tab(
                        item: items[i],
                        icon: i < icons.length ? icons[i] : null,
                        selected: i == selected,
                        onPressed: () {
                          if (i != selectedIndex) onSelected(i);
                        },
                      ),
                    ),
                ],
              ),
            ],
          );
        },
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
      container: true,
      child: Pressable(
        onPressed: onPressed,
        pressedScale: 0.9,
        semanticLabel: item.label,
        child: ExcludeSemantics(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: <Widget>[
              _icon(palette),
              const SizedBox(height: 3),
              AnimatedDefaultTextStyle(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : _duration,
                style: context.textTheme.labelSmall!.copyWith(
                  color: color,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: 0.1,
                ),
                child: Text(
                  item.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _icon(RoadwayPalette palette) {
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
          NativeNavigationIcon.trips => RoadwayIcons.route,
        };
    // Selecting pours the accent fill in and pops the icon; at rest the fill
    // is a faint shade of the outline.
    return AnimatedDuotoneIcon(
      glyph,
      selected: selected,
      size: 24,
      color: palette.inkMuted,
      selectedColor: palette.routes,
      secondaryColor: palette.inkMuted.withValues(alpha: 0.16),
      selectedSecondaryColor: palette.routes.withValues(alpha: 0.35),
    );
  }
}
