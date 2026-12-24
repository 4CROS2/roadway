import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/core/state/status.dart';
import 'package:roadway/src/core/state/value_getter.dart';

part '{{name.snakeCase()}}_state.dart';

/// Holds [{{name.pascalCase()}}State] for its screen.
class {{name.pascalCase()}}Cubit extends Cubit<{{name.pascalCase()}}State> {
  {{name.pascalCase()}}Cubit() : super(const {{name.pascalCase()}}State());

  /// Back to how it started.
  void reset() => emit(const {{name.pascalCase()}}State());
}
