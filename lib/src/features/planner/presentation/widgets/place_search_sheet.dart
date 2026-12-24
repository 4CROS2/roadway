import 'package:roadway/src/core/state/status.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/app_glyph.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';
import 'package:roadway/src/features/planner/presentation/cubit/place_search_cubit.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// Opens a sheet to search a place, and returns the one picked (null if
/// dismissed). With [offerCurrent], the traveller's own position comes first;
/// [suggestions] show before anything is typed.
Future<PlannerPlace?> showPlaceSearch(
  BuildContext context, {
  required String title,
  GeoPoint? near,
  bool offerCurrent = false,
  List<PlannerPlace> suggestions = const <PlannerPlace>[],
}) {
  return showModalBottomSheet<PlannerPlace>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext context) => BlocProvider<PlaceSearchCubit>(
      create: (_) =>
          PlaceSearchCubit(repository: sl<PlannerRepository>(), near: near),
      child: FractionallySizedBox(
        heightFactor: 0.9,
        child: _PlaceSearch(
          title: title,
          near: near,
          offerCurrent: offerCurrent,
          suggestions: suggestions,
        ),
      ),
    ),
  );
}

class _PlaceSearch extends StatelessWidget {
  const _PlaceSearch({
    required this.title,
    required this.near,
    required this.offerCurrent,
    required this.suggestions,
  });

  final String title;
  final GeoPoint? near;
  final bool offerCurrent;
  final List<PlannerPlace> suggestions;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final PlaceSearchCubit search = context.read<PlaceSearchCubit>();
    void pick(PlannerPlace place) => Navigator.of(context).pop(place);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Text(
            title,
            style: text.titleLarge!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24),
          child: RoadwayTextField(
            label: 'Ciudad, pueblo o lugar',
            autofocus: true,
            textInputAction: TextInputAction.search,
            textCapitalization: TextCapitalization.words,
            onChanged: search.changed,
            trailing: Padding(
              padding: const EdgeInsets.all(14),
              child: AppGlyphIcon(
                AppGlyph.search,
                size: 20,
                color: palette.inkMuted,
                accent: palette.routes.withValues(alpha: 0.3),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Expanded(
          child: Builder(
            builder: (BuildContext context) {
              final PlaceSearchState state = context
                  .watch<PlaceSearchCubit>()
                  .state;

              final bool typed =
                  state.query.length >= PlaceSearchCubit.minLength;
              final List<Widget> rows = <Widget>[
                if (offerCurrent && !typed)
                  _PlaceRow(
                    icon: RoadwayIcons.crosshair,
                    tint: palette.routes,
                    title: 'Tu ubicación',
                    subtitle: near == null
                        ? 'Cuando el GPS la encuentre'
                        : 'Salir desde donde estás',
                    onPressed: () => pick(
                      PlannerPlace.current(near ?? const GeoPoint(0, 0)),
                    ),
                  ),
                if (!typed && suggestions.isNotEmpty) ...<Widget>[
                  const _SheetLabel('Ideas para tu próximo viaje'),
                  for (final PlannerPlace place in suggestions)
                    _PlaceRow(
                      icon: RoadwayIcons.mountains,
                      tint: palette.places,
                      title: place.name,
                      subtitle: place.area,
                      onPressed: () => pick(place),
                    ),
                ],
                if (typed)
                  for (final PlannerPlace place in state.results)
                    _PlaceRow(
                      icon: RoadwayIcons.mapPin,
                      tint: palette.routes,
                      title: place.name,
                      subtitle: place.area,
                      onPressed: () => pick(place),
                    ),
              ];
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  AnimatedOpacity(
                    opacity: state.status == Status.loading ? 1 : 0,
                    duration: const Duration(milliseconds: 150),
                    child: LinearProgressIndicator(
                      minHeight: 2,
                      color: palette.routes,
                      backgroundColor: Colors.transparent,
                    ),
                  ),
                  if (state.status == Status.failure)
                    _SearchNote(
                      message: state.offline
                          ? 'Sin conexión. Revisa tu internet.'
                          : 'No pudimos buscar ahora.',
                      action: 'Reintentar',
                      onAction: search.retry,
                    )
                  else if (state.empty)
                    const _SearchNote(
                      message:
                          'No encontramos lugares con ese nombre en Colombia.',
                    ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      children: rows,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    );
  }
}

class _SheetLabel extends StatelessWidget {
  const _SheetLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 16, 8, 6),
      child: Text(
        label,
        style: context.textTheme.labelLarge!.copyWith(
          color: context.palette.inkMuted,
        ),
      ),
    );
  }
}

class _SearchNote extends StatelessWidget {
  const _SearchNote({required this.message, this.action, this.onAction});

  final String message;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Text(
              message,
              style: context.textTheme.bodyMedium!.copyWith(
                color: palette.inkMuted,
              ),
            ),
          ),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    );
  }
}

class _PlaceRow extends StatelessWidget {
  const _PlaceRow({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    required this.onPressed,
  });

  final DuotoneIconData icon;
  final Color tint;
  final String title;
  final String subtitle;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Pressable(
      onPressed: onPressed,
      pressedScale: 0.98,
      semanticLabel: subtitle.isEmpty ? title : '$title, $subtitle',
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
        child: Row(
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: tint.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: DuotoneIcon(
                icon,
                size: 22,
                color: tint,
                secondaryColor: tint.withValues(alpha: 0.35),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodyLarge!.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (subtitle.isNotEmpty)
                    Text(
                      subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall!.copyWith(color: palette.inkMuted),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
