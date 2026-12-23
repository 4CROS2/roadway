import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/form_controls.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// Opens a sheet listing [items] with a search field, and returns the picked
/// one (null if dismissed). Long lists such as makes stay quick to scan.
Future<T?> showSearchPicker<T>(
  BuildContext context, {
  required String title,
  required List<T> items,
  required String Function(T) labelOf,
  T? selected,
  bool searchable = true,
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
    builder: (BuildContext context) => FractionallySizedBox(
      heightFactor: 0.85,
      child: _SearchPicker<T>(
        title: title,
        items: items,
        labelOf: labelOf,
        selected: selected,
        searchable: searchable,
      ),
    ),
  );
}

class _SearchPicker<T> extends StatefulWidget {
  const _SearchPicker({
    required this.title,
    required this.items,
    required this.labelOf,
    required this.selected,
    required this.searchable,
  });

  final String title;
  final List<T> items;
  final String Function(T) labelOf;
  final T? selected;
  final bool searchable;

  @override
  State<_SearchPicker<T>> createState() => _SearchPickerState<T>();
}

class _SearchPickerState<T> extends State<_SearchPicker<T>> {
  String _query = '';

  static String _fold(String value) => value
      .toLowerCase()
      .replaceAll(RegExp('[áà]'), 'a')
      .replaceAll(RegExp('[éè]'), 'e')
      .replaceAll(RegExp('[íì]'), 'i')
      .replaceAll(RegExp('[óò]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u');

  @override
  Widget build(BuildContext context) {
    final RoadwayPalette palette = context.palette;
    final TextTheme text = context.textTheme;
    final String query = _fold(_query.trim());
    final List<T> shown = query.isEmpty
        ? widget.items
        : widget.items
              .where((T item) => _fold(widget.labelOf(item)).contains(query))
              .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 12),
          child: Text(
            widget.title,
            style: text.titleLarge!.copyWith(
              color: palette.ink,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        if (widget.searchable)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: RoadwayTextField(
              label: 'Buscar',
              autofocus: widget.items.length > 12,
              textInputAction: TextInputAction.search,
              onChanged: (String value) => setState(() => _query = value),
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
          child: shown.isEmpty
              ? Center(
                  child: Text(
                    'Nada coincide con “$_query”.',
                    style: text.bodyMedium!.copyWith(color: palette.inkMuted),
                  ),
                )
              : ListView.builder(
                  itemCount: shown.length,
                  itemBuilder: (BuildContext context, int index) {
                    final T item = shown[index];
                    final bool isSelected = item == widget.selected;
                    return ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 24,
                      ),
                      title: Text(
                        widget.labelOf(item),
                        style: text.bodyLarge!.copyWith(
                          color: palette.ink,
                          fontWeight: isSelected
                              ? FontWeight.w600
                              : FontWeight.w400,
                        ),
                      ),
                      trailing: isSelected
                          ? DuotoneIcon(
                              RoadwayIcons.check,
                              color: palette.ink,
                              secondaryColor: Colors.transparent,
                            )
                          : null,
                      onTap: () => Navigator.of(context).pop(item),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
