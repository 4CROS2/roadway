import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/core/state/status.dart';
import 'package:roadway/src/core/state/value_getter.dart';
import 'package:roadway/src/features/{{name.snakeCase()}}/domain/entity/{{entity.snakeCase()}}.dart';
import 'package:roadway/src/features/{{name.snakeCase()}}/domain/repository/{{name.snakeCase()}}_repository.dart';
{{#usecase}}import 'package:roadway/src/features/{{name.snakeCase()}}/domain/usecase/{{name.snakeCase()}}_usecase.dart';
{{/usecase}}
part '{{name.snakeCase()}}_state.dart';

/// Loads the {{name.lowerCase()}} for [{{name.pascalCase()}}State].
class {{name.pascalCase()}}Cubit extends Cubit<{{name.pascalCase()}}State> {
  {{name.pascalCase()}}Cubit({required this._source}) : super(const {{name.pascalCase()}}State());

  final {{#usecase}}{{name.pascalCase()}}Usecase{{/usecase}}{{^usecase}}{{name.pascalCase()}}Repository{{/usecase}} _source;

  /// Loads them; with some already shown, refreshes them in place.
  Future<void> load() async {
    final bool shown = state.status == Status.ready;
    emit(
      shown
          ? state.copyWith(refreshing: true, message: () => null)
          : state.copyWith(status: Status.loading, message: () => null),
    );
    try {
      final List<{{entity.pascalCase()}}> items = await _source.list();
      if (isClosed) return;
      emit(
        state.copyWith(status: Status.ready, items: items, refreshing: false),
      );
    } on {{name.pascalCase()}}Failure catch (failure) {
      if (isClosed) return;
      emit(
        state.copyWith(
          status: shown ? Status.ready : Status.failure,
          refreshing: false,
          message: () => _message(failure),
        ),
      );
    }
  }

  static String _message({{name.pascalCase()}}Failure failure) => switch (failure.reason) {
    {{name.pascalCase()}}FailureReason.offline =>
      'Sin conexión. Revisa tu internet e inténtalo de nuevo.',
    {{name.pascalCase()}}FailureReason.unavailable =>
      'No pudimos cargar la información. Inténtalo en un momento.',
  };
}
