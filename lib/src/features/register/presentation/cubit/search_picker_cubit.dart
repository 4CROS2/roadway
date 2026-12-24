import 'package:equatable/equatable.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

enum PickerRowKind { header, item, custom }

/// One line of the picker's list.
final class PickerRow<T> extends Equatable {
  const PickerRow.header(this.text) : kind = PickerRowKind.header, item = null;
  const PickerRow.item(T this.item, this.text) : kind = PickerRowKind.item;
  const PickerRow.custom(this.text) : kind = PickerRowKind.custom, item = null;

  final PickerRowKind kind;
  final T? item;

  /// The header title, the item label, or the typed text to use as is.
  final String text;

  @override
  List<Object?> get props => <Object?>[kind, item, text];
}

final class SearchPickerState<T> extends Equatable {
  const SearchPickerState({this.query = '', this.rows = const []});

  final String query;
  final List<PickerRow<T>> rows;

  SearchPickerState<T> copyWith({String? query, List<PickerRow<T>>? rows}) =>
      SearchPickerState<T>(query: query ?? this.query, rows: rows ?? this.rows);

  @override
  List<Object?> get props => <Object?>[query, rows];
}

/// Filters a long list as the traveller types: featured items first under
/// their own header when nothing is typed, matches ignoring case and
/// accents, and, when [allowCustom], the typed text itself as a choice when
/// no item matches it exactly (a model newer than the catalog).
class SearchPickerCubit<T> extends Cubit<SearchPickerState<T>> {
  SearchPickerCubit({
    required List<T> items,
    required String Function(T) labelOf,
    List<T> featured = const [],
    this.featuredTitle = 'Populares',
    this.allTitle = 'Todas',
    this.allowCustom = false,
  }) : _items = <(T, String, String)>[
         for (final T item in items) (item, labelOf(item), fold(labelOf(item))),
       ],
       _featured = <(T, String)>[
         for (final T item in featured) (item, labelOf(item)),
       ],
       super(SearchPickerState<T>()) {
    emit(state.copyWith(rows: _rows('')));
  }

  /// Item, label and folded label, computed once: typing stays quick on
  /// lists of hundreds.
  final List<(T, String, String)> _items;
  final List<(T, String)> _featured;
  final String featuredTitle;
  final String allTitle;
  final bool allowCustom;

  void search(String query) {
    if (query == state.query) return;
    emit(state.copyWith(query: query, rows: _rows(query)));
  }

  List<PickerRow<T>> _rows(String query) {
    final String typed = query.trim();
    final String folded = fold(typed);
    if (folded.isEmpty) {
      if (_featured.isEmpty) {
        return <PickerRow<T>>[
          for (final (T item, String label, _) in _items)
            PickerRow<T>.item(item, label),
        ];
      }
      return <PickerRow<T>>[
        PickerRow<T>.header(featuredTitle),
        for (final (T item, String label) in _featured)
          PickerRow<T>.item(item, label),
        PickerRow<T>.header(allTitle),
        for (final (T item, String label, _) in _items)
          PickerRow<T>.item(item, label),
      ];
    }
    final List<PickerRow<T>> starts = <PickerRow<T>>[];
    final List<PickerRow<T>> contains = <PickerRow<T>>[];
    bool exact = false;
    for (final (T item, String label, String key) in _items) {
      if (key == folded) exact = true;
      if (key.startsWith(folded)) {
        starts.add(PickerRow<T>.item(item, label));
      } else if (key.contains(folded)) {
        contains.add(PickerRow<T>.item(item, label));
      }
    }
    return <PickerRow<T>>[
      if (allowCustom && !exact) PickerRow<T>.custom(typed),
      ...starts,
      ...contains,
    ];
  }

  /// Lower case without accents or extra spaces.
  static String fold(String value) => value
      .toLowerCase()
      .replaceAll(RegExp('[áàä]'), 'a')
      .replaceAll(RegExp('[éèë]'), 'e')
      .replaceAll(RegExp('[íìï]'), 'i')
      .replaceAll(RegExp('[óòö]'), 'o')
      .replaceAll(RegExp('[úùü]'), 'u')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
}
