import 'package:roadway/src/core/state/status.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/{{name.snakeCase()}}/domain/entity/{{entity.snakeCase()}}.dart';
import 'package:roadway/src/features/{{name.snakeCase()}}/domain/repository/{{name.snakeCase()}}_repository.dart';
{{#usecase}}import 'package:roadway/src/features/{{name.snakeCase()}}/domain/usecase/{{name.snakeCase()}}_usecase.dart';
{{/usecase}}import 'package:roadway/src/features/{{name.snakeCase()}}/presentation/cubit/{{name.snakeCase()}}_cubit.dart';

class Fake{{name.pascalCase()}}Repository implements {{name.pascalCase()}}Repository {
  List<{{entity.pascalCase()}}> items = <{{entity.pascalCase()}}>[];
  {{name.pascalCase()}}Failure? failure;

  @override
  Future<List<{{entity.pascalCase()}}>> list() async {
    if (failure case final {{name.pascalCase()}}Failure failure) throw failure;
    return items;
  }
}

void main() {
  const {{entity.pascalCase()}} first = {{entity.pascalCase()}}(id: '1', name: 'Primero');
  late Fake{{name.pascalCase()}}Repository repository;

  setUp(() => repository = Fake{{name.pascalCase()}}Repository());

  {{name.pascalCase()}}Cubit build() => {{name.pascalCase()}}Cubit(
    source: {{#usecase}}{{name.pascalCase()}}Usecase(repository: repository){{/usecase}}{{^usecase}}repository{{/usecase}},
  );

  blocTest<{{name.pascalCase()}}Cubit, {{name.pascalCase()}}State>(
    'loads the {{name.lowerCase()}}',
    setUp: () => repository.items = <{{entity.pascalCase()}}>[first],
    build: build,
    act: ({{name.pascalCase()}}Cubit cubit) => cubit.load(),
    expect: () => const <{{name.pascalCase()}}State>[
      {{name.pascalCase()}}State(),
      {{name.pascalCase()}}State(status: Status.ready, items: <{{entity.pascalCase()}}>[first]),
    ],
  );

  blocTest<{{name.pascalCase()}}Cubit, {{name.pascalCase()}}State>(
    'says why when the first load fails',
    setUp: () =>
        repository.failure = const {{name.pascalCase()}}Failure({{name.pascalCase()}}FailureReason.offline),
    build: build,
    act: ({{name.pascalCase()}}Cubit cubit) => cubit.load(),
    expect: () => const <{{name.pascalCase()}}State>[
      {{name.pascalCase()}}State(),
      {{name.pascalCase()}}State(
        status: Status.failure,
        message: 'Sin conexión. Revisa tu internet e inténtalo de nuevo.',
      ),
    ],
  );

  blocTest<{{name.pascalCase()}}Cubit, {{name.pascalCase()}}State>(
    'a failed refresh keeps the list on screen',
    build: build,
    seed: () => const {{name.pascalCase()}}State(status: Status.ready, items: <{{entity.pascalCase()}}>[first]),
    act: ({{name.pascalCase()}}Cubit cubit) {
      repository.failure = const {{name.pascalCase()}}Failure({{name.pascalCase()}}FailureReason.unavailable);
      return cubit.load();
    },
    expect: () => const <{{name.pascalCase()}}State>[
      {{name.pascalCase()}}State(status: Status.ready, items: <{{entity.pascalCase()}}>[first], refreshing: true),
      {{name.pascalCase()}}State(
        status: Status.ready,
        items: <{{entity.pascalCase()}}>[first],
        message: 'No pudimos cargar la información. Inténtalo en un momento.',
      ),
    ],
  );
}
