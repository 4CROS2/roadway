import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:meta/meta.dart';
import 'package:roadway/src/features/home/domain/entity/home_snapshot.dart';
import 'package:roadway/src/features/home/domain/usecase/home_usecase.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_estimate.dart';
import 'package:roadway/src/features/trip/domain/entity/trip_progress.dart';

part 'home_state.dart';

class HomeCubit extends Cubit<HomeState> {
  new({required this._usecase}) : super(const HomeLoading());

  final HomeUsecase _usecase;

  Future<void> load() async {
    emit(const HomeLoading());
    try {
      final HomeSnapshot snapshot = await _usecase.load();
      emit(
        HomeLoaded(
          snapshot: snapshot,
          progress: _usecase.progressOf(snapshot),
          estimates: _usecase.estimatesOf(snapshot),
        ),
      );
    } on Exception catch (error) {
      emit(HomeFailure(error));
    }
  }

  /// Records that the intro animation finished (or was skipped).
  void markIntroPlayed() {
    final HomeState current = state;
    if (current is HomeLoaded && !current.introPlayed) {
      emit(current.copyWith(introPlayed: true));
    }
  }
}
