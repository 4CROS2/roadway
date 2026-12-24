part of '{{name.snakeCase()}}_cubit.dart';

final class {{name.pascalCase()}}State extends Equatable {
  const {{name.pascalCase()}}State({
    this.status = Status.loading,
    this.items = const <{{entity.pascalCase()}}>[],
    this.refreshing = false,
    this.message,
  });

  final Status status;
  final List<{{entity.pascalCase()}}> items;

  /// Reloading while the list stays on screen.
  final bool refreshing;

  /// What went wrong, ready to show.
  final String? message;

  {{name.pascalCase()}}State copyWith({
    Status? status,
    List<{{entity.pascalCase()}}>? items,
    bool? refreshing,
    ValueGetter<String?>? message,
  }) => {{name.pascalCase()}}State(
    status: status ?? this.status,
    items: items ?? this.items,
    refreshing: refreshing ?? this.refreshing,
    message: message != null ? message() : this.message,
  );

  @override
  List<Object?> get props => <Object?>[status, items, refreshing, message];
}
