part of 'home_cubit.dart';

@immutable
sealed class HomeState {
  const HomeState();
}

final class HomeLoading extends HomeState {
  const HomeLoading();
}

final class HomeLoaded extends HomeState {
  const HomeLoaded({
    required this.snapshot,
    this.progress,
    this.estimates = const <String, TripEstimate>{},
    this.introPlayed = false,
  });

  final HomeSnapshot snapshot;

  /// The active trip's progress, computed for the traveller's vehicle; null
  /// when planning.
  final TripProgress? progress;

  /// Cost of driving to each inspiration, by destination id.
  final Map<String, TripEstimate> estimates;

  /// Whether the route and highlighter already drew in, so returning to the
  /// tab shows them finished instead of replaying.
  final bool introPlayed;

  HomeLoaded copyWith({bool? introPlayed}) => HomeLoaded(
    snapshot: snapshot,
    progress: progress,
    estimates: estimates,
    introPlayed: introPlayed ?? this.introPlayed,
  );
}

final class HomeFailure extends HomeState {
  const HomeFailure(this.error);

  final Object error;
}
