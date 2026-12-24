{{#has_cubit}}import 'package:flutter_bloc/flutter_bloc.dart';
{{/has_cubit}}import 'package:material_ui/material_ui.dart';
{{#has_cubit}}import 'package:roadway/injection_container.dart';
{{/has_cubit}}import 'package:roadway/src/core/theme/roadway_palette.dart';
{{#has_cubit}}import 'package:roadway/src/features/{{feature.snakeCase()}}/presentation/cubit/{{cubit.snakeCase()}}_cubit.dart';
{{/has_cubit}}
/// "{{title}}".
class {{name.pascalCase()}}Page extends StatelessWidget {
  const {{name.pascalCase()}}Page({super.key});

  @override
  Widget build(BuildContext context) {
{{#has_cubit}}    return BlocProvider<{{cubit.pascalCase()}}Cubit>(
      create: (_) => sl<{{cubit.pascalCase()}}Cubit>(),
      child: const _{{name.pascalCase()}}View(),
    );
  }
}

class _{{name.pascalCase()}}View extends StatelessWidget {
  const _{{name.pascalCase()}}View();

  @override
  Widget build(BuildContext context) {
    final {{cubit.pascalCase()}}State state = context.watch<{{cubit.pascalCase()}}Cubit>().state;
{{/has_cubit}}    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    return Scaffold(
      backgroundColor: palette.background,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: <Widget>[
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 8),
              sliver: SliverToBoxAdapter(
                child: Semantics(
                  header: true,
                  child: Text(
                    '{{title}}',
                    style: text.headlineMedium!.copyWith(
                      color: palette.ink,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.8,
                    ),
                  ),
                ),
              ),
            ),
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                24,
                8,
                24,
                MediaQuery.paddingOf(context).bottom + 24,
              ),
              sliver: SliverList.list(
                children: <Widget>[
{{#has_cubit}}                  Text(
                    state.status.name,
                    style: text.bodyLarge!.copyWith(color: palette.inkMuted),
                  ),
{{/has_cubit}}                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
