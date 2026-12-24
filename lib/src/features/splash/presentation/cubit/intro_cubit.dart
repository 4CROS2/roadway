import 'dart:async';

import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'intro_state.dart';

/// The launch animation's lifecycle: it plays once, then leaves when the app
/// knows where to go (the stored session is checked), or after [maxWait]
/// at most, so a slow check never holds the traveller on it.
class IntroCubit extends Cubit<IntroState> {
  IntroCubit({
    required bool appReady,
    required Stream<bool> readiness,
    Duration maxWait = const Duration(seconds: 6),
  }) : super(IntroState(appReady: appReady)) {
    _readiness = readiness.listen((bool ready) {
      if (ready) _ready();
    });
    _timeout = Timer(maxWait, _ready);
  }

  StreamSubscription<bool>? _readiness;
  Timer? _timeout;

  /// The animation reached its end.
  void played() {
    if (state.played) return;
    _settle(state.copyWith(played: true));
  }

  /// The exit animation finished: the overlay goes away.
  void left() => emit(state.copyWith(status: IntroStatus.done));

  void _ready() {
    if (isClosed || state.appReady) return;
    _settle(state.copyWith(appReady: true));
  }

  void _settle(IntroState next) {
    emit(
      next.status == IntroStatus.playing && next.played && next.appReady
          ? next.copyWith(status: IntroStatus.leaving)
          : next,
    );
  }

  @override
  Future<void> close() async {
    _timeout?.cancel();
    await _readiness?.cancel();
    return super.close();
  }
}
