import 'dart:io';

import 'package:mason/mason.dart';

/// Formats only the generated files.
Future<void> run(HookContext context) async {
  final String feature = (context.vars['feature'] as String).snakeCase;
  final String name = (context.vars['name'] as String).snakeCase;
  final bool fvm = File('.fvmrc').existsSync();
  final List<String> paths = <String>[
    for (final String path in <String>['lib/src/features/$feature/presentation/cubit/${name}_cubit.dart', 'lib/src/features/$feature/presentation/cubit/${name}_state.dart', 'test/features/$feature/${name}_cubit_test.dart'])
      if (File(path).existsSync()) path,
  ];
  final ProcessResult result = await Process.run(
    fvm ? 'fvm' : 'dart',
    <String>[if (fvm) 'dart', 'format', ...paths],
  );
  if (result.exitCode != 0) {
    context.logger.warn('No pude formatear: ${result.stderr}');
  }
}
