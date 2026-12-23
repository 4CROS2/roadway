part of 'tab_history_cubit.dart';

final class TabHistoryState extends Equatable {
  const TabHistoryState({this.stack = const <int>[TabHistoryCubit.home]});

  /// Tab indices, oldest first; the last one is showing.
  final List<int> stack;

  int get current => stack.last;

  bool get canGoBack => stack.length > 1;

  TabHistoryState copyWith({List<int>? stack}) =>
      TabHistoryState(stack: stack ?? this.stack);

  @override
  List<Object?> get props => <Object?>[stack];
}
