// Runs Roadway's checks and prints one line per check, with details only
// for the ones that fail:
//
//   fvm dart run tool/check.dart                    # analyze, bloc lint, tests
//   fvm dart run tool/check.dart test/features/trips # tests of some paths only
//   fvm dart run tool/check.dart --api              # also roadway-api (Go)
//   fvm dart run tool/check.dart --no-tests
import 'dart:io';

import 'package:mason_logger/mason_logger.dart';

/// Most lines of a failing check's output that are shown.
const int _detailLines = 40;

Future<void> main(List<String> args) async {
  final Logger logger = Logger();
  final bool api = args.contains('--api');
  final bool tests = !args.contains('--no-tests');
  final List<String> testPaths = <String>[
    for (final String arg in args)
      if (!arg.startsWith('--')) arg,
  ];
  final bool fvm = File('.fvmrc').existsSync();
  List<String> dart(List<String> rest) => <String>[
    if (fvm) 'fvm',
    'dart',
    ...rest,
  ];
  List<String> flutter(List<String> rest) => <String>[
    if (fvm) 'fvm',
    'flutter',
    ...rest,
  ];

  final List<_Check> checks = <_Check>[
    _Check(
      'Análisis',
      dart(<String>['analyze', 'lib', 'test', 'tool']),
      summary: (String out) => _match(out, RegExp(r'No issues found!')) ?? '',
      relevant: (String line) => line.contains(' - '),
    ),
    _Check(
      'bloc lint',
      dart(<String>['run', 'bloc_tools:bloc', 'lint', '.']),
      summary: (String out) => _match(out, RegExp(r'\d+ issues? found')) ?? '',
      relevant: (String line) =>
          line.startsWith('warning') ||
          line.startsWith('error') ||
          line.contains('-->'),
    ),
    if (tests)
      _Check(
        'Tests',
        flutter(<String>['test', '--reporter', 'expanded', ...testPaths]),
        summary: (String out) =>
            _match(
              out,
              RegExp(r'\+(\d+)(?: ~\d+)?: All tests passed!'),
              1,
            )?.let((String n) => '$n pasan') ??
            '',
        relevant: (String line) =>
            line.contains('[E]') ||
            line.contains('Expected:') ||
            line.contains('Actual:') ||
            line.contains('Which:') ||
            line.contains('Error:') ||
            line.contains('Failing tests') ||
            line.trimLeft().startsWith('test/') ||
            line.contains('[E]'),
      ),
    if (api) ...<_Check>[
      _Check(
        'API: go vet',
        <String>['go', 'vet', './...'],
        workingDirectory: '../roadway-api',
        relevant: (_) => true,
      ),
      _Check(
        'API: go test',
        <String>['go', 'test', './...'],
        workingDirectory: '../roadway-api',
        summary: (String out) =>
            '${RegExp(r'^ok\s', multiLine: true).allMatches(out).length} '
            'paquetes ok',
        relevant: (String line) =>
            !line.startsWith('ok ') && !line.contains('[no test files]'),
      ),
    ],
  ];

  int failed = 0;
  for (final _Check check in checks) {
    if (!await check.run(logger)) failed++;
  }
  if (failed == 0) {
    logger.success('Todo en orden.');
  } else {
    logger.err('$failed de ${checks.length} verificaciones fallaron.');
  }
  exit(failed == 0 ? 0 : 1);
}

final class _Check {
  _Check(
    this.label,
    this.command, {
    this.workingDirectory,
    this.summary,
    required this.relevant,
  });

  final String label;
  final List<String> command;
  final String? workingDirectory;

  /// A short note for the success line, from the command's output.
  final String Function(String output)? summary;

  /// The output lines worth showing when the check fails.
  final bool Function(String line) relevant;

  Future<bool> run(Logger logger) async {
    final Progress progress = logger.progress(label);
    final ProcessResult result;
    try {
      result = await Process.run(
        command.first,
        command.sublist(1),
        workingDirectory: workingDirectory,
      );
    } on ProcessException catch (error) {
      progress.fail('$label: no se pudo ejecutar (${error.message})');
      return false;
    }
    final String output = '${result.stdout}\n${result.stderr}';
    if (result.exitCode == 0) {
      final String note = summary?.call(output) ?? '';
      progress.complete('$label${note.isEmpty ? '' : ': $note'}');
      return true;
    }
    progress.fail('$label falló');
    final List<String> lines = output
        .split('\n')
        .map((String line) => line.trimRight())
        .where((String line) => line.isNotEmpty && relevant(line))
        .toList();
    final Iterable<String> shown = lines.isEmpty
        ? output.trim().split('\n').reversed.take(15).toList().reversed
        : lines.take(_detailLines);
    for (final String line in shown) {
      logger.info('  $line');
    }
    if (lines.length > _detailLines) {
      logger.info('  … y ${lines.length - _detailLines} líneas más');
    }
    return false;
  }
}

String? _match(String text, RegExp pattern, [int group = 0]) =>
    pattern.firstMatch(text)?.group(group);

extension<T extends Object> on T {
  R let<R>(R Function(T value) apply) => apply(this);
}
