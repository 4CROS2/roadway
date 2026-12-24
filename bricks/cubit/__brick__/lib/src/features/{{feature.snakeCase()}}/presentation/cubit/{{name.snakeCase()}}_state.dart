part of '{{name.snakeCase()}}_cubit.dart';

final class {{name.pascalCase()}}State extends Equatable {
  const {{name.pascalCase()}}State({this.status = Status.initial, this.message});

  final Status status;

  /// What went wrong, ready to show.
  final String? message;

  {{name.pascalCase()}}State copyWith({Status? status, ValueGetter<String?>? message}) =>
      {{name.pascalCase()}}State(
        status: status ?? this.status,
        message: message != null ? message() : this.message,
      );

  @override
  List<Object?> get props => <Object?>[status, message];
}
