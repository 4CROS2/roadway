import 'package:roadway/src/core/state/status.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/formatters.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/core/ui/widgets/numeric_text.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/destination/domain/entity/destination.dart';
import 'package:roadway/src/features/drive/presentation/cubit/drive_cubit.dart';
import 'package:roadway/src/features/home/presentation/cubit/home_cubit.dart';
import 'package:roadway/src/features/location/presentation/cubit/vehicle_location_cubit.dart';
import 'package:roadway/src/features/planner/domain/entity/planner_place.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_plan.dart';
import 'package:roadway/src/features/planner/domain/entity/trip_request.dart';
import 'package:roadway/src/features/planner/domain/repository/planner_repository.dart';
import 'package:roadway/src/features/planner/presentation/cubit/planner_cubit.dart';
import 'package:roadway/src/features/planner/presentation/widgets/date_time_picker.dart';
import 'package:roadway/src/features/planner/presentation/widgets/place_search_sheet.dart';
import 'package:roadway/src/features/planner/presentation/widgets/plan_map.dart';
import 'package:roadway/src/features/planner/presentation/widgets/planner_format.dart';
import 'package:roadway/src/features/planner/presentation/widgets/route_widgets.dart';
import 'package:roadway/src/features/planner/presentation/widgets/trip_form.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// The trip planner: where to, when, and the costed routes to choose from.
class PlannerPage extends StatefulWidget {
  const PlannerPage({super.key});

  @override
  State<PlannerPage> createState() => _PlannerPageState();
}

class _PlannerPageState extends State<PlannerPage> {
  final PlannerCubit _planner = sl<PlannerCubit>();
  final VehicleLocationCubit _location = sl<VehicleLocationCubit>();

  @override
  void initState() {
    super.initState();
    _planner.start();
    _location.start();
    _onLocation(_location.state);
  }

  void _onLocation(VehicleLocationState location) {
    switch (location) {
      case VehicleLocated(:final spot):
        _planner.locate(spot.position);
      case VehicleLocationUnavailable():
        _planner.locationUnavailable();
      case VehicleLocationPending():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    // The cubit outlives the page (a singleton), so the plan survives
    // switching tabs; provide it without taking ownership.
    return BlocProvider<PlannerCubit>.value(
      value: _planner,
      child: BlocListener<VehicleLocationCubit, VehicleLocationState>(
        bloc: _location,
        listener: (_, VehicleLocationState location) => _onLocation(location),
        child: ColoredBox(
          color: context.palette.background,
          child: BlocProvider<HomeCubit>.value(
            value: sl<HomeCubit>(),
            child: Builder(
              builder: (BuildContext context) {
                final HomeState home = context.watch<HomeCubit>().state;
                final PlannerState state = context.watch<PlannerCubit>().state;
                return _PlannerView(
                  state: state,
                  ideas: switch (home) {
                    HomeLoaded(:final snapshot) => <PlannerPlace>[
                      for (final Destination destination
                          in snapshot.inspiration)
                        PlannerPlace(
                          id: 'idea-${destination.id}',
                          name: destination.name,
                          area: destination.region,
                          point: destination.position,
                        ),
                    ],
                    _ => const <PlannerPlace>[],
                  },
                  position: switch (_location.state) {
                    VehicleLocated(:final spot) => spot.position,
                    _ => null,
                  },
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _PlannerView extends StatelessWidget {
  const _PlannerView({
    required this.state,
    required this.ideas,
    required this.position,
  });

  final PlannerState state;

  /// Destinations from the home screen, as quick picks.
  final List<PlannerPlace> ideas;
  final GeoPoint? position;

  Future<void> _pickOrigin(BuildContext context) async {
    final PlannerCubit planner = context.read<PlannerCubit>();
    final PlannerPlace? place = await showPlaceSearch(
      context,
      title: '¿Desde dónde sales?',
      near: position,
      offerCurrent: true,
    );
    if (place != null) planner.chooseOrigin(place);
  }

  Future<void> _pickDestination(BuildContext context) async {
    final PlannerCubit planner = context.read<PlannerCubit>();
    final PlannerPlace? place = await showPlaceSearch(
      context,
      title: '¿A dónde vas?',
      near: position ?? state.origin?.point,
      suggestions: ideas,
    );
    if (place != null) planner.chooseDestination(place);
  }

  Future<void> _pickDeparture(BuildContext context) async {
    final PlannerCubit planner = context.read<PlannerCubit>();
    final DateTime now = DateTime.now();
    final DateTime? picked = await pickDateTime(
      context,
      title: 'Salida',
      initial: state.departure ?? now.add(const Duration(hours: 1)),
      first: now,
      last: now.add(PlannerCubit.maxAhead),
    );
    if (picked != null) planner.setDeparture(picked);
  }

  Future<void> _pickReturn(BuildContext context) async {
    final PlannerCubit planner = context.read<PlannerCubit>();
    final DateTime now = DateTime.now();
    final DateTime from = state.departure ?? now;
    final DateTime? picked = await pickDateTime(
      context,
      title: 'Regreso',
      initial: state.returnAt ?? from.add(const Duration(days: 2)),
      first: from.isAfter(now) ? from : now,
      last: now.add(PlannerCubit.maxAhead),
    );
    if (picked != null) planner.setReturn(picked);
  }

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final MediaQueryData media = MediaQuery.of(context);
    final PlannerCubit planner = context.read<PlannerCubit>();
    final DateTime now = DateTime.now();

    return CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: <Widget>[
        SliverPadding(
          padding: EdgeInsets.fromLTRB(24, media.padding.top + 20, 24, 0),
          sliver: SliverList.list(
            children: <Widget>[
              Text(
                'Planea tu viaje',
                style: text.display.copyWith(color: palette.ink),
              ),
              const SizedBox(height: 6),
              Text(
                'Rutas alternas, tráfico, peajes, consumo y clima en el camino.',
                style: text.bodyMedium!.copyWith(color: palette.inkMuted),
              ),
              const SizedBox(height: 20),
              PlacesCard(
                origin: state.origin,
                destination: state.destination,
                originError: state.errorFor(PlannerField.origin),
                destinationError: state.errorFor(PlannerField.destination),
                onOrigin: () => _pickOrigin(context),
                onDestination: () => _pickDestination(context),
                onSwap: state.destination == null ? null : planner.swap,
              ),
            ],
          ),
        ),
        if (ideas.isNotEmpty)
          SliverToBoxAdapter(
            child: _IdeaChips(
              ideas: ideas,
              selected: state.destination,
              onPick: planner.chooseDestination,
            ),
          ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
          sliver: SliverList.list(
            children: <Widget>[
              TripKindToggle(kind: state.kind, onKind: planner.setKind),
              const SizedBox(height: 12),
              PlannerCard(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Column(
                  children: <Widget>[
                    PickerRow(
                      icon: RoadwayIcons.calendar,
                      tint: palette.routes,
                      label: 'Salida',
                      value: switch (state.departure) {
                        final DateTime departure => PlannerFormat.dateTime(
                          departure,
                          now: now,
                        ),
                        null => 'Ahora',
                      },
                      error: state.errorFor(PlannerField.departure),
                      onPressed: () => _pickDeparture(context),
                      trailing: state.departure == null
                          ? null
                          : TextButton(
                              onPressed: () => planner.setDeparture(null),
                              child: const Text('Ahora'),
                            ),
                    ),
                    if (state.kind == TripKind.roundTrip) ...<Widget>[
                      Padding(
                        padding: const EdgeInsets.only(left: 72),
                        child: Divider(height: 1, color: palette.outline),
                      ),
                      PickerRow(
                        icon: RoadwayIcons.clock,
                        tint: palette.lodging,
                        label: 'Regreso',
                        value: switch (state.returnAt) {
                          final DateTime back => PlannerFormat.dateTime(
                            back,
                            now: now,
                          ),
                          null => 'Elige la fecha',
                        },
                        error: state.errorFor(PlannerField.returnAt),
                        onPressed: () => _pickReturn(context),
                      ),
                    ],
                    Padding(
                      padding: const EdgeInsets.only(left: 72),
                      child: Divider(height: 1, color: palette.outline),
                    ),
                    VehicleRow(
                      vehicle: state.vehicle,
                      error: state.vehicleLoaded
                          ? state.errorFor(PlannerField.vehicle)
                          : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              PrimaryButton(
                label: state.status == PlannerStatus.planned
                    ? 'Actualizar rutas'
                    : 'Ver rutas',
                busy: state.planning,
                onPressed: planner.plan,
              ),
            ],
          ),
        ),
        ..._results(context, state),
        SliverToBoxAdapter(child: SizedBox(height: media.padding.bottom + 120)),
      ],
    );
  }

  List<Widget> _results(BuildContext context, PlannerState state) {
    final PlannerCubit planner = context.read<PlannerCubit>();
    switch (state.status) {
      case PlannerStatus.editing:
        return const <Widget>[];
      case PlannerStatus.planning:
        return const <Widget>[SliverToBoxAdapter(child: _PlanningNote())];
      case PlannerStatus.failure:
        return <Widget>[
          SliverToBoxAdapter(
            child: _FailureNote(
              noRoute: state.failure == PlannerFailureReason.noRoute,
              message: state.failureMessage ?? '',
              onRetry: planner.plan,
            ),
          ),
        ];
      case PlannerStatus.planned:
        final TripPlan plan = state.plan!;
        final LegPlan leg = state.shownLeg ?? plan.outbound;
        if (leg.options.isEmpty) {
          // Only the drive back can come empty: the outbound always has one.
          return <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
              sliver: SliverList.list(
                children: <Widget>[
                  _LegToggle(
                    showingReturn: state.showingReturn,
                    onChanged: planner.showReturn,
                  ),
                  const SizedBox(height: 14),
                  const _InfoNote(
                    icon: RoadwayIcons.route,
                    message:
                        'No encontramos una ruta de regreso para esa hora.',
                  ),
                ],
              ),
            ),
          ];
        }
        final int selected = state.shownIndex.clamp(0, leg.options.length - 1);
        final RouteOption option = leg.options[selected];
        return <Widget>[
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
            sliver: SliverList.list(
              children: <Widget>[
                _SectionHeading(
                  leg.options.length == 1
                      ? '1 ruta'
                      : '${leg.options.length} rutas para elegir',
                  subtitle:
                      'Sales ${PlannerFormat.dateTime(leg.departure, now: DateTime.now())}',
                ),
                if (plan.inbound != null) ...<Widget>[
                  const SizedBox(height: 12),
                  _LegToggle(
                    showingReturn: state.showingReturn,
                    onChanged: planner.showReturn,
                  ),
                ],
                const SizedBox(height: 14),
                ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: SizedBox(
                    height: 230,
                    child: PlanMap(leg: leg, selected: selected),
                  ),
                ),
                const SizedBox(height: 14),
                for (int i = 0; i < leg.options.length; i++)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: RouteOptionCard(
                      option: leg.options[i],
                      index: i,
                      selected: i == selected,
                      onPressed: () => planner.selectOption(i),
                    ),
                  ),
                const _SectionHeading('Costo del trayecto'),
                const SizedBox(height: 12),
                CostBreakdown(option: option),
                const SizedBox(height: 8),
                _SectionHeading(
                  'Clima en la ruta',
                  subtitle: option.weather == null
                      ? null
                      : 'A la hora en que pasas por cada punto',
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
          SliverToBoxAdapter(
            child: switch (option.weather) {
              final List<RouteWeather> weather when weather.isNotEmpty =>
                RouteWeatherStrip(weather: weather),
              _ => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: _InfoNote(
                  icon: RoadwayIcons.cloudSun,
                  message: switch (plan.weatherFrom) {
                    final DateTime from =>
                      'El pronóstico estará disponible desde el '
                          '${PlannerFormat.day(from)}.',
                    null => 'No hay pronóstico para esta ruta por ahora.',
                  },
                ),
              ),
            },
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            sliver: SliverList.list(
              children: <Widget>[
                if (option.alerts.isNotEmpty)
                  RouteAlerts(alerts: option.alerts),
                const SizedBox(height: 8),
                _TripTotal(state: state),
                const SizedBox(height: 16),
                if (state.drive case (final request, final route)) ...<Widget>[
                  PrimaryButton(
                    label: 'Ir a la ruta',
                    onPressed: () {
                      sl<DriveCubit>().prepare(request, route);
                      context.push('/drive');
                    },
                  ),
                  const SizedBox(height: 12),
                ],
                _SaveButton(state: state, onSave: planner.save),
                if (plan.sources.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 24),
                  Text(
                    'Fuentes: ${plan.sources.join(' · ')}',
                    style: context.textTheme.bodySmall!.copyWith(
                      color: context.palette.inkMuted,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ];
    }
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading(this.title, {this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: text.titleLarge!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
              letterSpacing: -0.4,
            ),
          ),
          if (subtitle != null)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                subtitle!,
                style: text.bodyMedium!.copyWith(color: palette.inkMuted),
              ),
            ),
        ],
      ),
    );
  }
}

class _IdeaChips extends StatelessWidget {
  const _IdeaChips({
    required this.ideas,
    required this.selected,
    required this.onPick,
  });

  final List<PlannerPlace> ideas;
  final PlannerPlace? selected;
  final ValueChanged<PlannerPlace> onPick;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return SizedBox(
      height: 56,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 4),
        itemCount: ideas.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (BuildContext context, int index) {
          final PlannerPlace idea = ideas[index];
          final bool chosen = selected?.id == idea.id;
          return Pressable(
            onPressed: () => onPick(idea),
            semanticLabel: 'Ir a ${idea.name}',
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: chosen
                    ? palette.places.withValues(alpha: 0.16)
                    : palette.surface,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: chosen ? palette.places : palette.outline,
                ),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  DuotoneIcon(
                    RoadwayIcons.mountains,
                    size: 16,
                    color: palette.places,
                    secondaryColor: palette.places.withValues(alpha: 0.35),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    idea.name,
                    style: context.textTheme.labelLarge!.copyWith(
                      color: palette.ink,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _LegToggle extends StatelessWidget {
  const _LegToggle({required this.showingReturn, required this.onChanged});

  final bool showingReturn;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    Widget pill(String label, bool returnLeg) {
      final bool active = showingReturn == returnLeg;
      return Expanded(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => onChanged(returnLeg),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 220),
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? palette.routes : Colors.transparent,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              label,
              style: context.textTheme.labelLarge!.copyWith(
                color: active ? Colors.white : palette.inkMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: palette.outline),
      ),
      child: Row(children: <Widget>[pill('Ida', false), pill('Regreso', true)]),
    );
  }
}

class _PlanningNote extends StatelessWidget {
  const _PlanningNote();

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
      child: PlannerCard(
        child: Row(
          children: <Widget>[
            const SizedBox(
              width: 22,
              height: 22,
              child: CircularProgressIndicator.adaptive(strokeWidth: 2.4),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                'Calculando rutas, tráfico, peajes y clima…',
                style: context.textTheme.bodyMedium!.copyWith(
                  color: palette.ink,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FailureNote extends StatelessWidget {
  const _FailureNote({
    required this.noRoute,
    required this.message,
    required this.onRetry,
  });

  final bool noRoute;
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final Color tint = noRoute
        ? palette.fuel
        : Theme.of(context).colorScheme.error;
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 32, 24, 0),
      child: PlannerCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                TintedIcon(
                  noRoute ? RoadwayIcons.route : RoadwayIcons.warningCircle,
                  tint: tint,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    noRoute ? 'Sin ruta' : 'No pudimos planear el viaje',
                    style: text.titleMedium!.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: text.bodyMedium!.copyWith(color: palette.inkMuted),
            ),
            if (!noRoute) ...<Widget>[
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton(
                  onPressed: onRetry,
                  child: const Text('Reintentar'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _InfoNote extends StatelessWidget {
  const _InfoNote({required this.icon, required this.message});

  final DuotoneIconData icon;
  final String message;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: palette.routes.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: <Widget>[
          DuotoneIcon(
            icon,
            size: 24,
            color: palette.routes,
            secondaryColor: palette.places.withValues(alpha: 0.5),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: context.textTheme.bodyMedium!.copyWith(color: palette.ink),
            ),
          ),
        ],
      ),
    );
  }
}

class _TripTotal extends StatelessWidget {
  const _TripTotal({required this.state});

  final PlannerState state;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final bool roundTrip = state.chosenReturn != null;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: palette.routes.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        children: <Widget>[
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  roundTrip ? 'Total ida y vuelta' : 'Total del viaje',
                  style: text.titleSmall!.copyWith(
                    color: palette.ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                Text(
                  state.totalMissesTolls
                      ? 'Energía y peajes con tarifa conocida'
                      : 'Energía y peajes de las rutas elegidas',
                  style: text.bodySmall!.copyWith(color: palette.inkMuted),
                ),
              ],
            ),
          ),
          NumericText(
            Formatters.money(state.totalCost!),
            value: state.totalCost!.units,
            style: text.figureLarge.copyWith(color: palette.routes),
          ),
        ],
      ),
    );
  }
}

class _SaveButton extends StatelessWidget {
  const _SaveButton({required this.state, required this.onSave});

  final PlannerState state;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final bool saved = state.saveStatus == Status.ready;
    final String? message = state.saveMessage;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        PrimaryButton(
          label: saved ? 'Viaje guardado' : 'Guardar viaje',
          busy: state.saveStatus == Status.loading,
          onPressed: saved ? null : onSave,
        ),
        if (message != null)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Row(
              children: <Widget>[
                DuotoneIcon(
                  saved ? RoadwayIcons.check : RoadwayIcons.info,
                  size: 18,
                  color: saved
                      ? palette.charging
                      : Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    message,
                    style: context.textTheme.bodySmall!.copyWith(
                      color: saved ? palette.charging : palette.ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
