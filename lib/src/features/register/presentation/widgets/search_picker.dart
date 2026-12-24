import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway/src/features/register/presentation/cubit/search_picker_cubit.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// Opens a sheet listing [items] with a search field, and returns the picked
/// one (null if dismissed).
///
/// [featured] items are listed first under [featuredTitle] while nothing is
/// typed. With [custom], whatever the traveller types can be used as is when
/// nothing matches it exactly — for a model newer than the catalog — and
/// [emptyHint] explains it when [items] is empty.
Future<T?> showSearchPicker<T>(
  BuildContext context, {
  required String title,
  required List<T> items,
  required String Function(T) labelOf,
  T? selected,
  bool searchable = true,
  List<T> featured = const [],
  String featuredTitle = 'Populares',
  String allTitle = 'Todas',
  T Function(String typed)? custom,
  String? emptyHint,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
    ),
    builder: (BuildContext context) => BlocProvider<SearchPickerCubit<T>>(
      create: (_) => SearchPickerCubit<T>(
        items: items,
        labelOf: labelOf,
        featured: featured,
        featuredTitle: featuredTitle,
        allTitle: allTitle,
        allowCustom: custom != null,
      ),
      child: FractionallySizedBox(
        heightFactor: 0.85,
        child: _SearchPicker<T>(
          title: title,
          selected: selected,
          searchable: searchable || custom != null,
          autofocus: items.length > 12 || (items.isEmpty && custom != null),
          custom: custom,
          emptyHint: emptyHint,
        ),
      ),
    ),
  );
}

class _SearchPicker<T> extends StatelessWidget {
  const _SearchPicker({
    required this.title,
    required this.selected,
    required this.searchable,
    required this.autofocus,
    required this.custom,
    required this.emptyHint,
  });

  final String title;
  final T? selected;
  final bool searchable;
  final bool autofocus;
  final T Function(String typed)? custom;
  final String? emptyHint;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final SearchPickerCubit<T> cubit = context.read<SearchPickerCubit<T>>();
    final SearchPickerState<T> state = context
        .watch<SearchPickerCubit<T>>()
        .state;
    final String typed = state.query.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Text(
            title,
            style: text.titleLarge!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (searchable)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: RoadwayTextField(
              label: custom == null ? 'Buscar' : 'Buscar o escribir',
              autofocus: autofocus,
              textCapitalization: custom == null
                  ? TextCapitalization.none
                  : TextCapitalization.words,
              textInputAction: TextInputAction.done,
              onChanged: cubit.search,
              onSubmitted: (String value) {
                final String chosen = value.trim();
                // Enter takes the typed text when it is a choice of its own.
                if (custom != null &&
                    chosen.isNotEmpty &&
                    state.rows.firstOrNull?.kind == PickerRowKind.custom) {
                  Navigator.of(context).pop(custom!(chosen));
                }
              },
              trailing: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: DuotoneIcon(
                  RoadwayIcons.search,
                  color: palette.inkMuted,
                ),
              ),
            ),
          ),
        Expanded(
          child: state.rows.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 32),
                    child: Text(
                      typed.isEmpty
                          ? (emptyHint ?? 'No hay opciones.')
                          : 'Nada coincide con “$typed”.',
                      textAlign: TextAlign.center,
                      style: text.bodyMedium!.copyWith(color: palette.inkMuted),
                    ),
                  ),
                )
              : ListView.builder(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.manual,
                  itemCount: state.rows.length,
                  itemBuilder: (BuildContext context, int index) {
                    final PickerRow<T> row = state.rows[index];
                    return switch (row.kind) {
                      PickerRowKind.header => _Header(row.text),
                      PickerRowKind.custom => _CustomRow(
                        text: row.text,
                        onPressed: () =>
                            Navigator.of(context).pop(custom!(row.text)),
                      ),
                      PickerRowKind.item => _ItemRow(
                        label: row.text,
                        selected: row.item == selected,
                        onPressed: () => Navigator.of(context).pop(row.item),
                      ),
                    };
                  },
                ),
        ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 16, 24, 6),
    child: Semantics(
      header: true,
      child: Text(
        title.toUpperCase(),
        style: context.textTheme.labelMedium!.copyWith(
          color: context.palette.inkMuted,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
        ),
      ),
    ),
  );
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      selected: selected,
      title: Text(
        label,
        style: context.textTheme.bodyLarge!.copyWith(
          color: palette.ink,
          fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
        ),
      ),
      trailing: selected
          ? DuotoneIcon(
              RoadwayIcons.check,
              color: palette.routes,
              secondaryColor: Colors.transparent,
            )
          : null,
      onTap: onPressed,
    );
  }
}

/// "Usar «X»": the typed text as a choice, for what the catalog lacks.
class _CustomRow extends StatelessWidget {
  const _CustomRow({required this.text, required this.onPressed});

  final String text;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme theme = context.textTheme;
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 24),
      leading: Container(
        width: 36,
        height: 36,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: palette.routes.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(10),
        ),
        child: DuotoneIcon(RoadwayIcons.plus, size: 20, color: palette.routes),
      ),
      title: Text(
        'Usar «$text»',
        style: theme.bodyLarge!.copyWith(
          color: palette.routes,
          fontWeight: FontWeight.w600,
        ),
      ),
      subtitle: Text(
        'No está en el catálogo; lo guardamos como lo escribiste.',
        style: theme.bodySmall!.copyWith(color: palette.inkMuted),
      ),
      onTap: onPressed,
    );
  }
}
