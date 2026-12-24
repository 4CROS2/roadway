import 'package:bloc_test/bloc_test.dart';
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

void main() {
  test('lists the featured makes first under their own header', () {
    expect(picker().state.rows, const <PickerRow<String>>[
      PickerRow<String>.header('Populares'),
      PickerRow<String>.item('Chevrolet', 'Chevrolet'),
      PickerRow<String>.item('Mazda', 'Mazda'),
      PickerRow<String>.header('Todas las marcas'),
      PickerRow<String>.item('BYD', 'BYD'),
      PickerRow<String>.item('Chevrolet', 'Chevrolet'),
      PickerRow<String>.item('Citroën', 'Citroën'),
      PickerRow<String>.item('Kia', 'Kia'),
      PickerRow<String>.item('Mazda', 'Mazda'),
    ]);
  });

  blocTest<SearchPickerCubit<String>, SearchPickerState<String>>(
    'matches ignoring case and accents, prefixes first',
    build: picker,
    act: (SearchPickerCubit<String> cubit) => cubit
      ..search('CITRO')
      ..search('a'),
    expect: () => const <SearchPickerState<String>>[
      SearchPickerState<String>(
        query: 'CITRO',
        rows: <PickerRow<String>>[
          PickerRow<String>.custom('CITRO'),
          PickerRow<String>.item('Citroën', 'Citroën'),
        ],
      ),
      // "a" starts none; Kia and Mazda contain it.
      SearchPickerState<String>(
        query: 'a',
        rows: <PickerRow<String>>[
          PickerRow<String>.custom('a'),
          PickerRow<String>.item('Kia', 'Kia'),
          PickerRow<String>.item('Mazda', 'Mazda'),
        ],
      ),
    ],
  );

  blocTest<SearchPickerCubit<String>, SearchPickerState<String>>(
    'offers the typed text unless it matches an item exactly',
    build: picker,
    act: (SearchPickerCubit<String> cubit) => cubit
      ..search('Chery')
      ..search('  kia '),
    expect: () => const <SearchPickerState<String>>[
      SearchPickerState<String>(
        query: 'Chery',
        rows: <PickerRow<String>>[PickerRow<String>.custom('Chery')],
      ),
      SearchPickerState<String>(
        query: '  kia ',
        rows: <PickerRow<String>>[PickerRow<String>.item('Kia', 'Kia')],
      ),
    ],
  );

  blocTest<SearchPickerCubit<String>, SearchPickerState<String>>(
    'without custom choices, typing only filters',
    build: () => picker(allowCustom: false),
    act: (SearchPickerCubit<String> cubit) => cubit.search('Tesla'),
    expect: () => const <SearchPickerState<String>>[
      SearchPickerState<String>(query: 'Tesla'),
    ],
  );

  blocTest<SearchPickerCubit<String>, SearchPickerState<String>>(
    'an empty catalog still accepts a typed model',
    build: () => picker(items: const <String>[], featured: const <String>[]),
    act: (SearchPickerCubit<String> cubit) => cubit.search('Tiggo 4 Pro'),
    expect: () => const <SearchPickerState<String>>[
      SearchPickerState<String>(
        query: 'Tiggo 4 Pro',
        rows: <PickerRow<String>>[PickerRow<String>.custom('Tiggo 4 Pro')],
      ),
    ],
  );
}
