import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/shell/presentation/cubit/tab_history_cubit.dart';

void main() {
  const int search = 1;
  const int profile = 2;

  test('from home, another tab is pushed', () {
    final TabHistoryCubit history = TabHistoryCubit()..select(search);
    expect(history.state.stack, <int>[TabHistoryCubit.home, search]);
    expect(history.state.canGoBack, isTrue);
  });

  test('between tabs that are not home, the top one is replaced', () {
    final TabHistoryCubit history = TabHistoryCubit()
      ..select(search)
      ..select(profile);
    expect(history.state.stack, <int>[TabHistoryCubit.home, profile]);
  });

  test('back from any tab lands on home, then there is nowhere to go', () {
    final TabHistoryCubit history = TabHistoryCubit()
      ..select(search)
      ..select(profile);
    history.back();
    expect(history.state.current, TabHistoryCubit.home);
    expect(history.state.canGoBack, isFalse);
    history.back();
    expect(history.state.stack, <int>[TabHistoryCubit.home]);
  });

  test('going home clears the history', () {
    final TabHistoryCubit history = TabHistoryCubit()
      ..select(search)
      ..select(TabHistoryCubit.home);
    expect(history.state.stack, <int>[TabHistoryCubit.home]);
    expect(history.state.canGoBack, isFalse);
  });

  test('selecting the tab already showing changes nothing', () {
    final TabHistoryCubit history = TabHistoryCubit()
      ..select(search)
      ..select(search);
    expect(history.state.stack, <int>[TabHistoryCubit.home, search]);
  });
}
