import 'package:roadway/src/core/state/status.dart';
import 'package:bloc_test/bloc_test.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/{{feature.snakeCase()}}/presentation/cubit/{{name.snakeCase()}}_cubit.dart';

void main() {
  test('starts in its initial state', () {
    expect({{name.pascalCase()}}Cubit().state, const {{name.pascalCase()}}State());
  });

  blocTest<{{name.pascalCase()}}Cubit, {{name.pascalCase()}}State>(
    'reset goes back to the initial state',
    build: {{name.pascalCase()}}Cubit.new,
    seed: () => const {{name.pascalCase()}}State(status: Status.failure, message: 'Error'),
    act: ({{name.pascalCase()}}Cubit cubit) => cubit.reset(),
    expect: () => const <{{name.pascalCase()}}State>[{{name.pascalCase()}}State()],
  );
}
