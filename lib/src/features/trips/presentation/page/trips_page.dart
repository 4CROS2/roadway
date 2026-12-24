import 'package:cupertino_ui/cupertino_ui.dart' show CupertinoDialogAction;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/planner/presentation/cubit/planner_cubit.dart';
import 'package:roadway/src/features/trips/domain/entity/saved_trip.dart';
import 'package:roadway/src/features/trips/presentation/cubit/trips_cubit.dart';
import 'package:roadway/src/features/trips/presentation/widgets/trip_card.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// The "Mis viajes" tab: the trips the traveller saved, upcoming first.
class TripsPage extends StatefulWidget {
  const TripsPage({super.key});

  @override
  State<TripsPage> createState() => _TripsPageState();
}

class _TripsPageState extends State<TripsPage> {
  final TripsCubit _cubit = sl<TripsCubit>();

  @override
  void initState() {
    super.initState();
    _cubit.load();
  }

  /// Plans the trip again in the planner, with today's traffic and weather.
  void _open(SavedTrip trip) {
    sl<PlannerCubit>().replan(
      origin: trip.origin,
      destination: trip.destination,
      kind: trip.kind,
      departure: trip.departure,
      returnAt: trip.returnAt,
    );
    context.go('/search');
  }

  Future<void> _delete(SavedTrip trip) async {
    final bool? confirmed = await showAdaptiveDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog.adaptive(
        title: const Text('¿Eliminar este viaje?'),
        content: Text(
          'Se borrará tu viaje de ${trip.origin.name} a '
          '${trip.destination.name}. No se puede deshacer.',
        ),
        actions: <Widget>[
          adaptiveAction(
            context,
            label: 'Cancelar',
            onPressed: () => Navigator.of(context).pop(false),
          ),
          adaptiveAction(
            context,
            label: 'Eliminar',
            destructive: true,
            onPressed: () => Navigator.of(context).pop(true),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await _cubit.delete(trip);
  }

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return BlocProvider<TripsCubit>.value(
      value: _cubit,
      child: BlocConsumer<TripsCubit, TripsState>(
        listenWhen: (TripsState before, TripsState now) =>
            now.message != null &&
            now.message != before.message &&
            now.status == TripsStatus.ready,
        listener: (BuildContext context, TripsState state) =>
            ScaffoldMessenger.of(context)
                .showSnackBar(SnackBar(content: Text(state.message!))),
        builder: (BuildContext context, TripsState state) {
          final DateTime now = DateTime.now();
          final List<SavedTrip> upcoming = state.upcoming(now);
          final List<SavedTrip> past = state.past(now);
          return ColoredBox(
            color: palette.background,
            child: SafeArea(
              bottom: false,
              child: RefreshIndicator.adaptive(
                onRefresh: _cubit.load,
                child: CustomScrollView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  slivers: <Widget>[
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
                      sliver: SliverToBoxAdapter(
                        child: Text(
                          'Mis viajes',
                          style: context.textTheme.headlineMedium!.copyWith(
                            color: palette.ink,
                            fontWeight: FontWeight.w600,
                            letterSpacing: -0.8,
                          ),
                        ),
                      ),
                    ),
                    ...switch (state.status) {
                      TripsStatus.loading => <Widget>[const _Loading()],
                      TripsStatus.failure => <Widget>[
                        _Message(
                          icon: RoadwayIcons.warningCircle,
                          title: 'No pudimos cargar tus viajes',
                          body: state.message ?? '',
                          action: 'Reintentar',
                          onAction: _cubit.load,
                        ),
                      ],
                      TripsStatus.disabled => <Widget>[
                        _Message(
                          icon: RoadwayIcons.info,
                          title: 'Pronto podrás guardar viajes',
                          body: state.message ?? '',
                        ),
                      ],
                      TripsStatus.ready when state.trips.isEmpty => <Widget>[
                        _Message(
                          icon: RoadwayIcons.route,
                          title: 'Aún no tienes viajes',
                          body:
                              'Planea uno y guárdalo: aquí verás su ruta, '
                              'su costo y cuándo sales.',
                          action: 'Planear un viaje',
                          onAction: () => context.go('/search'),
                        ),
                      ],
                      TripsStatus.ready => <Widget>[
                        if (upcoming.isNotEmpty)
                          ..._section('Próximos', upcoming, now),
                        if (past.isNotEmpty)
                          ..._section('Anteriores', past, now),
                      ],
                    },
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: MediaQuery.paddingOf(context).bottom + 16,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _section(String title, List<SavedTrip> trips, DateTime now) =>
      <Widget>[
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 20, 24, 10),
          sliver: SliverToBoxAdapter(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: context.textTheme.titleMedium!.copyWith(
                  color: context.palette.ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          sliver: SliverList.separated(
            itemCount: trips.length,
            separatorBuilder: (_, _) => const SizedBox(height: 12),
            itemBuilder: (BuildContext context, int index) {
              final SavedTrip trip = trips[index];
              return TripCard(
                key: ValueKey<String>(trip.id),
                trip: trip,
                now: now,
                onOpen: () => _open(trip),
                onDelete: () => _delete(trip),
              );
            },
          ),
        ),
      ];
}

/// A dialog action, Cupertino-styled on Apple platforms.
Widget adaptiveAction(
  BuildContext context, {
  required String label,
  required VoidCallback onPressed,
  bool destructive = false,
}) {
  final ThemeData theme = Theme.of(context);
  final bool apple =
      theme.platform == TargetPlatform.iOS ||
      theme.platform == TargetPlatform.macOS;
  if (apple) {
    return CupertinoDialogAction(
      onPressed: onPressed,
      isDestructiveAction: destructive,
      child: Text(label),
    );
  }
  return TextButton(
    onPressed: onPressed,
    style: destructive
        ? TextButton.styleFrom(foregroundColor: theme.colorScheme.error)
        : null,
    child: Text(label),
  );
}

class _Loading extends StatelessWidget {
  const _Loading();

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return SliverPadding(
      padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
      sliver: SliverList.separated(
        itemCount: 3,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, _) => Container(
          height: 150,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(20),
          ),
        ),
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });

  final DuotoneIconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(32, 24, 32, 120),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: <Widget>[
            Container(
              width: 72,
              height: 72,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: palette.routes.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: DuotoneIcon(
                icon,
                size: 34,
                color: palette.routes,
                secondaryColor: palette.routes.withValues(alpha: 0.35),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: text.titleLarge!.copyWith(
                color: palette.ink,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (body.isNotEmpty) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                body,
                textAlign: TextAlign.center,
                style: text.bodyLarge!.copyWith(color: palette.inkMuted),
              ),
            ],
            if (action != null) ...<Widget>[
              const SizedBox(height: 20),
              FilledButton(onPressed: onAction, child: Text(action!)),
            ],
          ],
        ),
      ),
    );
  }
}
