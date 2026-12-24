import 'package:mason/mason.dart';

/// `has_cubit` lets the template test whether a cubit was named.
void run(HookContext context) {
  final String cubit = (context.vars['cubit'] as String? ?? '').trim();
  context.vars = <String, Object?>{
    ...context.vars,
    'cubit': cubit,
    'has_cubit': cubit.isNotEmpty,
  };
}
