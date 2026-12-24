import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/staggered_entrance.dart';
import 'package:roadway/src/features/destination/domain/entity/destination.dart';
import 'package:roadway/src/features/home/domain/entity/home_snapshot.dart';
import 'package:roadway/src/features/home/presentation/cubit/home_cubit.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_header.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_sections.dart';
import 'package:roadway/src/features/home/presentation/widgets/parked_vehicle_card.dart';
import 'package:roadway/src/features/location/presentation/cubit/vehicle_location_cubit.dart';
import 'package:roadway/src/features/trip/domain/entity/trip.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_progress.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    // The cubit outlives the page (registered as a singleton), so the tab
    // keeps its state; provide it without taking ownership.
    return BlocProvider<HomeCubit>.value(
      value: sl<HomeCubit>(),
      child: Builder(
        builder: (BuildContext context) {
          final HomeState state = context.watch<HomeCubit>().state;

          return ColoredBox(
            color: context.palette.background,
            child: switch (state) {
              HomeLoading() => const Center(
                child: CircularProgressIndicator.adaptive(),
              ),
              HomeFailure() => _HomeFailureView(
                onRetry: context.read<HomeCubit>().load,
              ),
              final HomeLoaded loaded => HomeView(state: loaded),
            },
          );
        },
      ),
    );
  }
}

class HomeView extends StatefulWidget {
  const HomeView({super.key, required this.state});

  final HomeLoaded state;

  @override
  State<HomeView> createState() => _HomeViewState();
}

/// Holds only what needs a ticker: the entrance. Whether it plays is state,
/// read from and reported to [HomeCubit].
class _HomeViewState extends State<HomeView>
    with SingleTickerProviderStateMixin {
  /// The screen's one authored moment: sections settle in from below, one
  /// after another, and the travelled route draws itself.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  );
  late final Animation<double> _route = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.2, 1, curve: Curves.easeOutExpo),
  );

  @override
  void initState() {
    super.initState();
    // The car on the map follows the device; asks for permission once.
    sl<VehicleLocationCubit>().start();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_intro.isAnimating || _intro.isCompleted) return;
    if (widget.state.introPlayed || MediaQuery.disableAnimationsOf(context)) {
      _intro.value = 1;
      context.read<HomeCubit>().markIntroPlayed();
    } else {
      _intro.forward().whenCompleteOrCancel(() {
        if (mounted) context.read<HomeCubit>().markIntroPlayed();
      });
    }
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  void _openSearch() => context.go('/search');

  /// Lodging has its own screen; routes, fuel and charging open the planner.
  void _openCategory(PlaceCategory category) => switch (category) {
    PlaceCategory.lodging => context.push('/home/lodging'),
    PlaceCategory.fuel => context.push('/home/fuel'),
    PlaceCategory.evCharging => context.push('/home/charging'),
    _ => _openSearch(),
  };

  void _openDestination(Destination destination) =>
      context.push('/home/destination/${destination.id}');

  @override
  Widget build(BuildContext context) {
    final HomeSnapshot snapshot = widget.state.snapshot;
    final TripProgress? progress = widget.state.progress;
    final MediaQueryData media = MediaQuery.of(context);
    final double cardWidth = (media.size.width - 48) * 0.72;
    int order = 0;
    Widget enter(Widget child) =>
        StaggeredEntrance(animation: _intro, index: order++, child: child);

    return CustomScrollView(
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: <Widget>[
        SliverPersistentHeader(
          pinned: true,
          delegate: HomeHeaderDelegate(
            topInset: media.padding.top,
            vehicleName: snapshot.vehicle.model,
            categories: snapshot.categories,
            onSearch: _openSearch,
            onCategory: _openCategory,
          ),
        ),
        SliverList.list(
          children: <Widget>[
            if (progress != null) ...<Widget>[
              enter(const SectionTitle('Tu viaje en curso')),
              enter(
                BlocProvider<VehicleLocationCubit>.value(
                  value: sl<VehicleLocationCubit>(),
                  child: Builder(
                    builder: (BuildContext context) {
                      final VehicleLocationState location = context
                          .watch<VehicleLocationCubit>()
                          .state;
                      return ActiveTripCard(
                        progress: progress,
                        vehicle: snapshot.vehicle,
                        spot: switch (location) {
                          VehicleLocated(:final spot) => spot,
                          _ => null,
                        },
                        reveal: _route,
                        flyIn: false,
                        onPressed: _openSearch,
                      );
                    },
                  ),
                ),
              ),
            ] else if (ParkedVehicleCard.available) ...<Widget>[
              enter(SectionTitle('Tu ${snapshot.vehicle.model}')),
              enter(
                BlocProvider<VehicleLocationCubit>.value(
                  value: sl<VehicleLocationCubit>(),
                  child: Builder(
                    builder: (BuildContext context) {
                      final VehicleLocationState location = context
                          .watch<VehicleLocationCubit>()
                          .state;
                      return switch (location) {
                        VehicleLocated(:final spot) => ParkedVehicleCard(
                          vehicle: snapshot.vehicle,
                          spot: spot,
                        ),
                        VehicleLocationPending() => ParkedVehicleCard(
                          vehicle: snapshot.vehicle,
                        ),
                        VehicleLocationUnavailable() => const SizedBox.shrink(),
                      };
                    },
                  ),
                ),
              ),
            ],
            enter(
              SectionTitle(
                'Escapadas desde ${snapshot.home}',
                subtitle:
                    'Lo que cuesta llegar en tu ${snapshot.vehicle.model}',
              ),
            ),
            enter(
              SizedBox(
                height: cardWidth + 92,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  itemCount: snapshot.inspiration.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 16),
                  itemBuilder: (BuildContext context, int index) {
                    final Destination destination = snapshot.inspiration[index];
                    return DestinationCard(
                      destination: destination,
                      estimate: widget.state.estimates[destination.id],
                      energy: snapshot.vehicle.energy,
                      width: cardWidth,
                      onPressed: () => _openDestination(destination),
                    );
                  },
                ),
              ),
            ),
            if (snapshot.recentTrips.isNotEmpty) ...<Widget>[
              enter(const SectionTitle('Tus viajes')),
              for (final Trip trip in snapshot.recentTrips)
                enter(TripRow(trip: trip, onPressed: _openSearch)),
            ],
            enter(const SectionTitle('Tu vehículo')),
            enter(VehicleSummary(vehicle: snapshot.vehicle)),
            SizedBox(height: media.padding.bottom + 120),
          ],
        ),
      ],
    );
  }
}

class _HomeFailureView extends StatelessWidget {
  const _HomeFailureView({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Text(
              'No pudimos cargar tu viaje',
              style: context.textTheme.titleMedium!.copyWith(
                color: palette.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Revisa tu conexión e inténtalo de nuevo.',
              textAlign: TextAlign.center,
              style: context.textTheme.bodyMedium!.copyWith(
                color: palette.inkMuted,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(onPressed: onRetry, child: const Text('Reintentar')),
          ],
        ),
      ),
    );
  }
}
