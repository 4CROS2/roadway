import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/listenables.dart';
import 'package:roadway/src/core/ui/widgets/quick_action_row.dart';
import 'package:roadway/src/core/ui/widgets/section_header.dart';
import 'package:roadway/src/core/ui/widgets/snap_carousel.dart';
import 'package:roadway/src/core/ui/widgets/staggered_entrance.dart';
import 'package:roadway/src/features/home/domain/entity/home_snapshot.dart';
import 'package:roadway/src/features/home/presentation/cubit/home_cubit.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_cards.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_hero.dart';
import 'package:roadway/src/features/home/presentation/widgets/home_labels.dart';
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
      child: BlocBuilder<HomeCubit, HomeState>(
        builder: (BuildContext context, HomeState state) {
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

/// Holds only what needs a ticker or a scroll position: the intro animation
/// and the parallax. Whether the intro plays is state, read from and reported
/// to [HomeCubit].
class _HomeViewState extends State<HomeView>
    with SingleTickerProviderStateMixin {
  /// The screen's one authored moment: sections rise in, the travelled route
  /// draws itself and the progress fills.
  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1500),
  );
  late final Animation<double> _route = CurvedAnimation(
    parent: _intro,
    curve: const Interval(0.15, 1, curve: Curves.easeOutExpo),
  );

  final ScrollController _scrollController = ScrollController();
  final ValueNotifier<double> _scroll = ValueNotifier<double>(0);
  late final ValueListenable<double> _carYaw = _scroll.map(
    (double offset) => -offset * 0.004,
  );

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(
      () => _scroll.value = _scrollController.offset,
    );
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
    _scrollController.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _openSearch() => context.go('/search');

  @override
  Widget build(BuildContext context) {
    final HomeSnapshot snapshot = widget.state.snapshot;
    final TripProgress? progress = widget.state.progress;
    final RoadwayPalette palette = context.palette;
    final double bottomInset = MediaQuery.paddingOf(context).bottom;
    int order = 0;
    Widget enter(Widget child) =>
        StaggeredEntrance(animation: _intro, index: order++, child: child);

    return CustomScrollView(
      controller: _scrollController,
      slivers: <Widget>[
        SliverToBoxAdapter(
          child: HomeHero(
            travellerName: snapshot.travellerName,
            vehicle: snapshot.vehicle,
            progress: progress,
            scroll: _scroll,
            carYaw: _carYaw,
            reveal: _route,
            flyIn:
                !widget.state.introPlayed &&
                !MediaQuery.disableAnimationsOf(context),
            onSearch: _openSearch,
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(20, 28, 20, bottomInset + 32),
          sliver: SliverList.list(
            children: <Widget>[
              enter(
                QuickActionRow<PlaceCategory>(
                  items: snapshot.categories,
                  label: (PlaceCategory category) => category.label,
                  glyph: (PlaceCategory category) => category.glyph,
                  color: (PlaceCategory category) => category.color(palette),
                  onSelected: (_) => _openSearch(),
                ),
              ),
              if (progress != null) ...<Widget>[
                enter(const SectionHeader(title: 'Viaje en curso')),
                enter(ActiveTripCard(progress: progress, reveal: _route)),
              ],
              enter(const SectionHeader(title: 'Tu vehículo')),
              enter(VehicleCard(vehicle: snapshot.vehicle)),
              if (snapshot.recentTrips.isNotEmpty) ...<Widget>[
                enter(const SectionHeader(title: 'Viajes recientes')),
                enter(
                  SnapCarousel<Trip>(
                    items: snapshot.recentTrips,
                    height: 206,
                    itemBuilder: (BuildContext context, Trip trip) =>
                        RecentTripCard(trip: trip),
                  ),
                ),
              ],
            ],
          ),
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
