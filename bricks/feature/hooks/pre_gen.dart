import 'package:mason/mason.dart';

/// Turns the `source` choice into flags the templates can test.
void run(HookContext context) {
  final String source = context.vars['source'] as String;
  context.vars = <String, Object?>{
    ...context.vars,
    'is_roadway_api': source == 'roadway_api',
    'is_memory': source == 'memory',
  };
}
