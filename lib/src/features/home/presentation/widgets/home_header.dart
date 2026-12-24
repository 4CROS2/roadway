import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/home/domain/entity/home_snapshot.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
import 'package:roadway/src/features/weather/presentation/cubit/weather_cubit.dart';
import 'package:roadway/src/features/weather/presentation/widgets/weather_sky.dart';

/// The pinned top of the home: the live sky where the traveller is (with the
/// temperature and what the sky is doing), a search pill and the place
/// categories. A hairline and a soft shadow appear once content scrolls
/// under it.
final class HomeHeaderDelegate extends SliverPersistentHeaderDelegate {
  const HomeHeaderDelegate({
    required this.topInset,
    required this.vehicleName,
    required this.categories,
    required this.onSearch,
    required this.onCategory,
  });

  final double topInset;
  final String vehicleName;
  final List<PlaceCategory> categories;
  final VoidCallback onSearch;
  final ValueChanged<PlaceCategory> onCategory;

  static const double _top = 8;
  static const double _line = 26;
  static const double _pill = 60;
  static const double _strip = 78;

  @override
  double get maxExtent => topInset + _top + _line + 6 + _pill + 8 + _strip + 6;

  @override
  double get minExtent => maxExtent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    final RoadwayPalette palette = context.palette;
    final WeatherCubit? weather = sl.isRegistered<WeatherCubit>()
        ? sl<WeatherCubit>()
        : null;
    final double pillTop = topInset + _top + _line + 6;
    return _ScrolledUnder(
      scrolled: overlapsContent || shrinkOffset > 0,
      child: LiveWeatherSky(
        cubit: weather,
        // The sky melts into the background behind the pill, so the
        // categories sit on the plain background in both themes.
        layout: SkyLayout(
          fadeFrom: pillTop + _pill * 0.35,
          fadeTo: pillTop + _pill + 6,
          orbTop: topInset + _top + _line / 2,
        ),
        child: Padding(
          padding: EdgeInsets.only(top: topInset + _top),
          child: Column(
            children: <Widget>[
              SizedBox(
                height: _line,
                child: Padding(
                  padding: const EdgeInsets.only(left: 24, right: 64),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: WeatherSkyLine(cubit: weather),
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 20),
                child: SizedBox(
                  height: _pill,
                  child: _SearchPill(
                    vehicleName: vehicleName,
                    onPressed: onSearch,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SizedBox(
                height: _strip,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: categories.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 30),
                  itemBuilder: (BuildContext context, int index) {
                    final PlaceCategory category = categories[index];
                    return Pressable(
                      pressedScale: 0.92,
                      onPressed: () => onCategory(category),
                      semanticLabel: category.label,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          // Each place type in its own color, as on the map.
                          Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: category
                                  .color(palette)
                                  .withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: AppGlyphIcon(
                              category.glyph,
                              size: 24,
                              color: category.color(palette),
                              accent: category
                                  .color(palette)
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            category.label,
                            style: context.textTheme.labelMedium!.copyWith(
                              color: palette.inkMuted,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  bool shouldRebuild(covariant HomeHeaderDelegate oldDelegate) =>
      oldDelegate.topInset != topInset ||
      oldDelegate.vehicleName != vehicleName ||
      oldDelegate.categories != categories;
}

class _ScrolledUnder extends StatelessWidget {
  const _ScrolledUnder({required this.scrolled, required this.child});

  final bool scrolled;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: palette.background,
        border: Border(
          bottom: BorderSide(
            color: scrolled
                ? palette.outline
                : palette.outline.withValues(alpha: 0),
          ),
        ),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.shadow.withValues(alpha: scrolled ? 0.06 : 0),
            offset: const Offset(0, 4),
            blurRadius: 12,
          ),
        ],
      ),
      child: child,
    );
  }
}

class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.vehicleName, required this.onPressed});

  final String vehicleName;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.98,
      semanticLabel: 'Buscar destino',
      child: Hero(
        tag: 'home-search',
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(30),
            border: Border.all(color: palette.outline, width: 0.5),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: palette.shadow.withValues(alpha: 0.10),
                offset: const Offset(0, 3),
                blurRadius: 12,
              ),
              BoxShadow(
                color: palette.shadow.withValues(alpha: 0.04),
                offset: const Offset(0, 0.5),
                blurRadius: 1,
              ),
            ],
          ),
          child: Row(
            children: <Widget>[
              const SizedBox(width: 20),
              AppGlyphIcon(
                AppGlyph.search,
                size: 22,
                color: palette.ink,
                accent: palette.routes.withValues(alpha: 0.4),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '¿A dónde vamos?',
                      style: text.titleSmall!.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Text(
                      'Cualquier destino · en tu $vehicleName',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall!.copyWith(color: palette.inkMuted),
                    ),
                  ],
                ),
              ),
              Container(
                width: 38,
                height: 38,
                margin: const EdgeInsets.only(right: 11, left: 8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: palette.routes.withValues(alpha: 0.12),
                ),
                child: AppGlyphIcon(
                  AppGlyph.routes,
                  size: 18,
                  color: palette.routes,
                  accent: palette.routes.withValues(alpha: 0.35),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
