import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:roadway/src/core/state/status.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/injection_container.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/features/{{name.snakeCase()}}/domain/entity/{{entity.snakeCase()}}.dart';
import 'package:roadway/src/features/{{name.snakeCase()}}/presentation/cubit/{{name.snakeCase()}}_cubit.dart';

/// "{{title}}": the {{name.lowerCase()}} list.
class {{name.pascalCase()}}Page extends StatelessWidget {
  const {{name.pascalCase()}}Page({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<{{name.pascalCase()}}Cubit>(
      create: (_) => sl<{{name.pascalCase()}}Cubit>()..load(),
      child: const _{{name.pascalCase()}}View(),
    );
  }
}

class _{{name.pascalCase()}}View extends StatelessWidget {
  const _{{name.pascalCase()}}View();

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final {{name.pascalCase()}}Cubit cubit = context.read<{{name.pascalCase()}}Cubit>();
    final {{name.pascalCase()}}State state = context.watch<{{name.pascalCase()}}Cubit>().state;
    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: const Text('{{title}}')),
      body: switch (state.status) {
        Status.initial || Status.loading => const Center(
          child: CircularProgressIndicator.adaptive(),
        ),
        Status.failure => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  state.message ?? '',
                  textAlign: TextAlign.center,
                  style: text.bodyLarge!.copyWith(color: palette.inkMuted),
                ),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: cubit.load,
                  child: const Text('Reintentar'),
                ),
              ],
            ),
          ),
        ),
        Status.ready => RefreshIndicator.adaptive(
          onRefresh: cubit.load,
          child: ListView.separated(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(vertical: 8),
            itemCount: state.items.length,
            separatorBuilder: (_, _) => const Divider(height: 1),
            itemBuilder: (BuildContext context, int index) {
              final {{entity.pascalCase()}} item = state.items[index];
              return ListTile(
                key: ValueKey<String>(item.id),
                title: Text(item.name, style: TextStyle(color: palette.ink)),
              );
            },
          ),
        ),
      },
    );
  }
}
