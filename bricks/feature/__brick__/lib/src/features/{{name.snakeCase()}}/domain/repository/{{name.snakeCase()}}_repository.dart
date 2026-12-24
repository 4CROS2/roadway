import 'package:roadway/src/features/{{name.snakeCase()}}/domain/entity/{{entity.snakeCase()}}.dart';

/// The traveller's {{name.lowerCase()}}. Every failure is thrown as a
/// [{{name.pascalCase()}}Failure], never anything else.
abstract interface class {{name.pascalCase()}}Repository {
  Future<List<{{entity.pascalCase()}}>> list();
}

enum {{name.pascalCase()}}FailureReason {
  /// No connection, or it timed out.
  offline,

  /// The server could not answer now.
  unavailable,
}

final class {{name.pascalCase()}}Failure implements Exception {
  const {{name.pascalCase()}}Failure(this.reason, [this.detail = '']);

  final {{name.pascalCase()}}FailureReason reason;
  final String detail;

  @override
  String toString() => '{{name.pascalCase()}}Failure(${reason.name}): $detail';
}
