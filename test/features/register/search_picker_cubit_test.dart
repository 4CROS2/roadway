import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/features/register/presentation/cubit/search_picker_cubit.dart';

SearchPickerCubit<String> picker({
  List<String> items = const <String>[
    'BYD',
    'Chevrolet',
    'Citroën',
    'Kia',
    'Mazda',
  ],
  List<String> featured = const <String>['Chevrolet', 'Mazda'],
  bool allowCustom = true,
}) => SearchPickerCubit<String>(
  items: items,
  labelOf: (String s) => s,
  featured: featured,
  allTitle: 'Todas las marcas',
  allowCustom: allowCustom,
);

List<String> texts(SearchPickerCubit<String> cubit) => cubit.state.rows
    .map((PickerRow<String> r) => '${r.kind.name}:${r.text}')
    .toList();

void main() {
  test('lists the featured makes first under their own header', () {
    expect(texts(picker()), <String>[
      'header:Populares',
      'item:Chevrolet',
      'item:Mazda',
      'header:Todas las marcas',
      'item:BYD',
      'item:Chevrolet',
      'item:Citroën',
      'item:Kia',
      'item:Mazda',
    ]);
  });

  test('matches ignoring case and accents, prefixes first', () {
    final SearchPickerCubit<String> cubit = picker()..search('CITRO');
    expect(texts(cubit), <String>['custom:CITRO', 'item:Citroën']);
    cubit.search('a');
    // "a" starts none; Kia and Mazda contain it.
    expect(texts(cubit).skip(1), <String>['item:Kia', 'item:Mazda']);
  });

  test('offers the typed text unless it matches an item exactly', () {
    final SearchPickerCubit<String> cubit = picker()..search('Chery');
    expect(cubit.state.rows.first.kind, PickerRowKind.custom);
    expect(cubit.state.rows.first.text, 'Chery');
    cubit.search('  kia ');
    expect(texts(cubit), <String>['item:Kia']);
  });

  test('without custom choices, typing only filters', () {
    final SearchPickerCubit<String> cubit = picker(allowCustom: false)
      ..search('Tesla');
    expect(cubit.state.rows, isEmpty);
  });

  test('an empty catalog still accepts a typed model', () {
    final SearchPickerCubit<String> cubit = picker(
      items: const <String>[],
      featured: const <String>[],
    );
    expect(cubit.state.rows, isEmpty);
    cubit.search('Tiggo 4 Pro');
    expect(texts(cubit), <String>['custom:Tiggo 4 Pro']);
  });
}
