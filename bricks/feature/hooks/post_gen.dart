import 'dart:io';

import 'package:mason/mason.dart';

/// Registers the feature in lib/injection_container.dart and formats only
/// the generated files.
Future<void> run(HookContext context) async {
  final String snake = (context.vars['name'] as String).snakeCase;
  final String pascal = (context.vars['name'] as String).pascalCase;
  _register(context, snake, pascal);
  await _format(context, <String>[
    'lib/src/features/$snake',
    'test/features/$snake',
    'lib/injection_container.dart',
  ]);
  context.logger
    ..info('')
    ..info('Listo: lib/src/features/$snake')
    ..info('Falta: enlazar ${pascal}Page en el router '
        '(lib/src/core/router/branch/...) si es una pantalla nueva.');
}

void _register(HookContext context, String snake, String pascal) {
  final File file = File('lib/injection_container.dart');
  if (!file.existsSync()) {
    context.logger.warn('No encontré lib/injection_container.dart: '
        'registra initialize${pascal}Dependencies() a mano.');
    return;
  }
  String source = file.readAsStringSync();
  final String import = "import 'package:roadway/src/features/$snake/"
      "presentation/injection/injection_container.dart';";
  final String call = '  initialize${pascal}Dependencies();';
  if (source.contains(call)) return;

  // The import goes after the last feature injection import.
  final RegExp imports = RegExp(
    r"^import 'package:roadway/src/features/.*/injection_container\.dart';$",
    multiLine: true,
  );
  final RegExpMatch? lastImport = imports.allMatches(source).lastOrNull;
  if (lastImport != null) {
    source = source.replaceRange(lastImport.end, lastImport.end, '\n$import');
  } else {
    source = '$import\n$source';
  }

  // The call goes last in injectionContainer().
  final int start = source.indexOf('Future<void> injectionContainer()');
  final int end = start < 0 ? -1 : source.indexOf('\n}', start);
  if (end < 0) {
    context.logger.warn('Agrega $call a injectionContainer() a mano.');
  } else {
    source = source.replaceRange(end, end, '\n$call');
  }
  file.writeAsStringSync(source);
  context.logger.success('Registrada en lib/injection_container.dart');
}

Future<void> _format(HookContext context, List<String> paths) async {
  final bool fvm = File('.fvmrc').existsSync();
  final ProcessResult result = await Process.run(
    fvm ? 'fvm' : 'dart',
    <String>[if (fvm) 'dart', 'format', ...paths],
  );
  if (result.exitCode != 0) {
    context.logger.warn('No pude formatear: ${result.stderr}');
  }
}
