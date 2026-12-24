part of 'intro_cubit.dart';

enum IntroStatus { playing, leaving, done }

final class IntroState extends Equatable {
  const IntroState({
    this.status = IntroStatus.playing,
    this.played = false,
    this.appReady = false,
  });

  final IntroStatus status;

  /// The animation reached its end.
  final bool played;

  /// The app knows its first screen.
  final bool appReady;

  IntroState copyWith({IntroStatus? status, bool? played, bool? appReady}) =>
      IntroState(
        status: status ?? this.status,
        played: played ?? this.played,
        appReady: appReady ?? this.appReady,
      );

  @override
  List<Object?> get props => <Object?>[status, played, appReady];
}
