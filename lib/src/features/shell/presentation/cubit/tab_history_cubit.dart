import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

part 'tab_history_state.dart';

/// The order the traveller visited the tabs in, so back returns home.
///
/// From the home tab another tab is pushed on top; between two tabs that are
/// not home the top one is replaced; going home clears the history. So back
/// from any tab lands on home, and back on home leaves the app.
class TabHistoryCubit extends Cubit<TabHistoryState> {
  TabHistoryCubit() : super(const TabHistoryState());

  /// Index of the home tab.
  static const int home = 0;

  /// Records a move to the tab at [index].
  void select(int index) {
    final List<int> stack = state.stack;
    if (index == state.current) return;
    if (index == home) {
      emit(state.copyWith(stack: const <int>[home]));
    } else if (state.current == home) {
      emit(state.copyWith(stack: <int>[...stack, index]));
    } else {
      emit(
        state.copyWith(
          stack: <int>[...stack.sublist(0, stack.length - 1), index],
        ),
      );
    }
  }

  /// Steps back one tab; nothing when there is nowhere to go (already
  /// home, see [TabHistoryState.canGoBack]).
  void back() {
    if (!state.canGoBack) return;
    final List<int> stack = state.stack;
    emit(state.copyWith(stack: stack.sublist(0, stack.length - 1)));
  }
}
