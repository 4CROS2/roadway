import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/environment/environment.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/places/domain/entity/place.dart';
import 'package:roadway/src/features/places/presentation/cubit/places_cubit.dart';
import 'package:roadway/src/features/places/presentation/injection/injection_container.dart';
import 'package:roadway/src/features/places/presentation/widgets/place_card.dart';
import 'package:roadway/src/features/places/presentation/widgets/place_category_style.dart';
import 'package:roadway/src/features/places/presentation/widgets/place_detail_sheet.dart';
import 'package:roadway/src/features/places/presentation/widgets/places_map.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// Places of one [category] on a map with a list sheet over it: around the
/// traveller, or around [center] (a destination named [centerName]).
/// Lodging, fuel and charging share it; only the category changes.
class PlacesPage extends StatelessWidget {
  const PlacesPage({
    super.key,
    required this.category,
    this.center,
    this.centerName,
  });

  final PlaceCategory category;
  final GeoPoint? center;
  final String? centerName;

  @override
  Widget build(BuildContext context) {
    return BlocProvider<PlacesCubit>(
      create: (_) => sl<PlacesCubit>(
        param1: PlacesRequest(
          category: category,
          center: center,
          centerName: centerName,
        ),
      )..start(),
      child: const _PlacesView(),
    );
  }
}

class _PlacesView extends StatelessWidget {
  const _PlacesView();

  static const double _sheetInitial = 0.46;

  Future<void> _openPlace(BuildContext context, String id) async {
    final PlacesCubit cubit = context.read<PlacesCubit>();
    final Place? place = cubit.state.places
        .where((Place p) => p.id == id)
        .firstOrNull;
    if (place == null) return;
    cubit.select(id);
    await showPlaceDetail(
      context,
      place: place,
      attribution: cubit.state.attribution,
    );
    if (!cubit.isClosed) cubit.select(null);
  }

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final double height = MediaQuery.sizeOf(context).height;

    return Scaffold(
      backgroundColor: palette.background,
      body: Stack(
        children: <Widget>[
          Positioned.fill(
            bottom: height * 0.18,
            child: _MapLayer(
              bottomInset: height * (_sheetInitial - 0.18),
              onPlaceTap: (String id) => _openPlace(context, id),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  _RoundButton(
                    label: 'Volver',
                    onPressed: () => context.pop(),
                    child: AppGlyphIcon(
                      AppGlyph.back,
                      size: 18,
                      color: palette.ink,
                      accent: palette.routes.withValues(alpha: 0.35),
                    ),
                  ),
                  const Expanded(child: Center(child: _SearchAreaButton())),
                  const SizedBox(width: 48),
                ],
              ),
            ),
          ),
          DraggableScrollableSheet(
            initialChildSize: _sheetInitial,
            minChildSize: 0.2,
            maxChildSize: 0.92,
            snap: true,
            snapSizes: const <double>[_sheetInitial],
            builder: (BuildContext context, ScrollController controller) =>
                _ListSheet(
                  controller: controller,
                  onPlaceTap: (String id) => _openPlace(context, id),
                ),
          ),
        ],
      ),
    );
  }
}

/// The map once there is a point to show; a calm terrain-colored canvas
/// before that, or when maps are off (no Mapbox token).
class _MapLayer extends StatelessWidget {
  const _MapLayer({required this.bottomInset, required this.onPlaceTap});

  final double bottomInset;
  final ValueChanged<String> onPlaceTap;

  static bool get _mapsAvailable =>
      Environment().mapboxAccessToken.trim().isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Builder(
      builder: (BuildContext context) {
        // Rebuilds only when these change.
        context.select(
          (PlacesCubit cubit) => (
            cubit.state.center,
            cubit.state.radius,
            cubit.state.places,
            cubit.state.selectedId,
          ),
        );
        final PlacesState state = context.read<PlacesCubit>().state;

        final GeoPoint? center = state.center;
        if (center == null || !_mapsAvailable) {
          return DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[palette.terrainLow, palette.terrainHigh],
              ),
            ),
            child: Center(
              child: Opacity(
                opacity: 0.5,
                child: DuotoneIcon(
                  RoadwayIcons.map,
                  size: 56,
                  color: palette.inkMuted,
                  secondaryColor: palette.inkMuted.withValues(alpha: 0.3),
                ),
              ),
            ),
          );
        }
        return PlacesMap(
          center: center,
          radius: state.radius,
          places: state.places,
          selectedId: state.selectedId,
          color: state.category.color(palette),
          centerColor: palette.routes,
          bottomInset: bottomInset,
          onPlaceTap: onPlaceTap,
          onMoved: context.read<PlacesCubit>().mapMoved,
        );
      },
    );
  }
}

/// "Buscar en esta zona", shown after the map was moved away.
class _SearchAreaButton extends StatelessWidget {
  const _SearchAreaButton();

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Builder(
      builder: (BuildContext context) {
        // Rebuilds only when these change.
        context.select(
          (PlacesCubit cubit) =>
              (cubit.state.searchArea == null, cubit.state.category),
        );
        final PlacesState state = context.read<PlacesCubit>().state;

        final Color tone = state.category.color(palette);
        return AnimatedSwitcher(
          duration: const Duration(milliseconds: 220),
          transitionBuilder: (Widget child, Animation<double> animation) =>
              FadeTransition(
                opacity: animation,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.9, end: 1).animate(animation),
                  child: child,
                ),
              ),
          child: state.searchArea == null
              ? const SizedBox(height: 44)
              : Pressable(
                  key: const ValueKey<String>('search-area'),
                  onPressed: context.read<PlacesCubit>().searchArea,
                  semanticLabel: 'Buscar en esta zona',
                  child: Container(
                    height: 44,
                    padding: const EdgeInsets.symmetric(horizontal: 18),
                    decoration: BoxDecoration(
                      color: palette.surface,
                      borderRadius: BorderRadius.circular(22),
                      boxShadow: palette.raised(0.8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: <Widget>[
                        AppGlyphIcon(
                          AppGlyph.search,
                          size: 18,
                          color: tone,
                          accent: tone.withValues(alpha: 0.35),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Buscar en esta zona',
                          style: context.textTheme.labelLarge!.copyWith(
                            color: palette.ink,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        );
      },
    );
  }
}

class _ListSheet extends StatelessWidget {
  const _ListSheet({required this.controller, required this.onPlaceTap});

  final ScrollController controller;
  final ValueChanged<String> onPlaceTap;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: palette.background,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: palette.shadow.withValues(alpha: 0.16 * palette.elevation),
            offset: const Offset(0, -4),
            blurRadius: 24,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
        child: Builder(
          builder: (BuildContext context) {
            final PlacesState state = context.watch<PlacesCubit>().state;

            return CustomScrollView(
              controller: controller,
              slivers: <Widget>[
                SliverToBoxAdapter(child: _SheetHeader(state: state)),
                ..._body(context, state),
                SliverSafeArea(
                  top: false,
                  sliver: SliverToBoxAdapter(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
                      child: Text(
                        state.attribution,
                        style: context.textTheme.bodySmall!.copyWith(
                          color: palette.inkMuted,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  List<Widget> _body(BuildContext context, PlacesState state) {
    final PlacesCubit cubit = context.read<PlacesCubit>();
    final String plural = state.category.title.toLowerCase();
    switch (state.status) {
      case PlacesStatus.initial:
      case PlacesStatus.locating:
        return <Widget>[
          const SliverToBoxAdapter(
            child: _Message(
              title: 'Buscando tu ubicación…',
              detail: 'Te mostramos lo que tienes cerca.',
              busy: true,
            ),
          ),
        ];
      case PlacesStatus.loading:
        return <Widget>[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.separated(
              itemCount: 4,
              itemBuilder: (_, _) => const PlaceCardPlaceholder(),
              separatorBuilder: (_, _) => const SizedBox(height: 10),
            ),
          ),
        ];
      case PlacesStatus.failure:
        final bool location = state.failure == PlacesFailure.location;
        return <Widget>[
          SliverToBoxAdapter(
            child: _Message(
              title: location
                  ? 'No pudimos saber dónde estás'
                  : 'No pudimos cargar los $plural',
              detail: location
                  ? 'Activa la ubicación y permite que Roadway la use.'
                  : 'Revisa tu conexión e inténtalo de nuevo.',
              action: 'Reintentar',
              onAction: cubit.retry,
            ),
          ),
        ];
      case PlacesStatus.success when state.places.isEmpty:
        final int index = PlacesState.radii.indexOf(state.radius);
        final int? wider = index >= 0 && index + 1 < PlacesState.radii.length
            ? PlacesState.radii[index + 1]
            : null;
        return <Widget>[
          SliverToBoxAdapter(
            child: _Message(
              title: 'Sin $plural ${state.whereLabel}',
              detail: wider == null
                  ? 'No encontramos nada a ${radiusLabel(state.radius)}. '
                        'Mueve el mapa para buscar en otra zona.'
                  : 'No encontramos nada a ${radiusLabel(state.radius)}.',
              action: wider == null ? null : 'Ampliar a ${radiusLabel(wider)}',
              onAction: wider == null ? null : () => cubit.changeRadius(wider),
            ),
          ),
        ];
      case PlacesStatus.success:
        return <Widget>[
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverList.separated(
              itemCount: state.places.length,
              itemBuilder: (_, int index) {
                final Place place = state.places[index];
                return PlaceCard(
                  place: place,
                  selected: place.id == state.selectedId,
                  onPressed: () => onPlaceTap(place.id),
                );
              },
              separatorBuilder: (_, _) => const SizedBox(height: 10),
            ),
          ),
        ];
    }
  }
}

class _SheetHeader extends StatelessWidget {
  const _SheetHeader({required this.state});

  final PlacesState state;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final PlacesCubit cubit = context.read<PlacesCubit>();
    final Color tone = state.category.color(palette);
    final int count = state.places.length;
    final String subtitle = state.status == PlacesStatus.success && count > 0
        ? '${Intl.plural(count, locale: Formatters.locale, one: '1 resultado', other: '$count resultados')} '
              '${state.whereLabel}'
        : state.whereLabel[0].toUpperCase() + state.whereLabel.substring(1);
    final bool awayFromMe = state.centerName != null || state.fromMap;

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Center(
            child: Container(
              width: 36,
              height: 4,
              decoration: BoxDecoration(
                color: palette.outline,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: <Widget>[
              PlaceCategoryTile(category: state.category, size: 46),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      state.category.title,
                      style: text.titleLarge!.copyWith(
                        color: palette.ink,
                        fontWeight: FontWeight.w600,
                        letterSpacing: -0.4,
                      ),
                    ),
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodyMedium!.copyWith(color: palette.inkMuted),
                    ),
                  ],
                ),
              ),
              if (awayFromMe)
                _RoundButton(
                  label: 'Buscar cerca de mí',
                  onPressed: cubit.searchNearMe,
                  child: DuotoneIcon(
                    RoadwayIcons.crosshair,
                    size: 20,
                    color: tone,
                    secondaryColor: tone.withValues(alpha: 0.35),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 16),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: <Widget>[
                for (final int radius in PlacesState.radii)
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: _RadiusChip(
                      label: radiusLabel(radius),
                      selected: radius == state.radius,
                      color: tone,
                      onPressed: state.isBusy
                          ? null
                          : () => cubit.changeRadius(radius),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _RadiusChip extends StatelessWidget {
  const _RadiusChip({
    required this.label,
    required this.selected,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Semantics(
      selected: selected,
      button: true,
      label: 'Radio de $label',
      child: Pressable(
        onPressed: onPressed,
        pressedScale: 0.94,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: selected ? color : palette.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: selected ? color : palette.outline),
          ),
          child: Text(
            label,
            style: context.textTheme.labelLarge!.copyWith(
              color: selected ? Colors.white : palette.ink,
              fontWeight: FontWeight.w600,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ),
      ),
    );
  }
}

/// A centered state: what happened, what to do, and maybe one action.
class _Message extends StatelessWidget {
  const _Message({
    required this.title,
    required this.detail,
    this.action,
    this.onAction,
    this.busy = false,
  });

  final String title;
  final String detail;
  final String? action;
  final VoidCallback? onAction;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Color tone = context.read<PlacesCubit>().state.category.color(
      palette,
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 20, 32, 16),
      child: Column(
        children: <Widget>[
          if (busy)
            const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: SizedBox(
                width: 26,
                height: 26,
                child: CircularProgressIndicator.adaptive(strokeWidth: 2.5),
              ),
            ),
          Text(
            title,
            textAlign: TextAlign.center,
            style: text.titleMedium!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            detail,
            textAlign: TextAlign.center,
            style: text.bodyMedium!.copyWith(color: palette.inkMuted),
          ),
          if (action != null && onAction != null) ...<Widget>[
            const SizedBox(height: 16),
            Pressable(
              onPressed: onAction,
              semanticLabel: action,
              child: Container(
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 22),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tone.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Text(
                  action!,
                  style: text.labelLarge!.copyWith(
                    color: tone,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.label,
    required this.onPressed,
    required this.child,
  });

  final String label;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.9,
      semanticLabel: label,
      child: Container(
        width: 44,
        height: 44,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.surface,
          shape: BoxShape.circle,
          boxShadow: palette.raised(0.8),
        ),
        child: child,
      ),
    );
  }
}
