import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway_native_navigation/roadway_native_navigation.dart';
import 'package:roadway_native_navigation/src/native_navigation_bar.dart'
    show navigationConfigJson;
import 'package:roadway_native_navigation/src/native_numeric_text.dart'
    show numericTextConfigJson;

const List<NativeNavigationItem> _items = <NativeNavigationItem>[
  NativeNavigationItem(label: 'Inicio', icon: NativeNavigationIcon.home),
  NativeNavigationItem(label: 'Buscar', icon: NativeNavigationIcon.search),
];

Widget _bar({
  required ValueChanged<int> onItemSelected,
  int selectedIndex = 0,
}) {
  return MaterialApp(
    home: Scaffold(
      bottomNavigationBar: NativeNavigationBar(
        items: _items,
        selectedIndex: selectedIndex,
        onItemSelected: onItemSelected,
        customBuilder: (context, items, selected, onSelected) => Row(
          children: <Widget>[
            for (int i = 0; i < items.length; i++)
              TextButton(
                onPressed: () => onSelected(i),
                child: Text(
                  i == selected ? '[${items[i].label}]' : items[i].label,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

void main() {
  tearDown(() => NativeNavigationCapabilities.debugCurrent = null);

  testWidgets('uses the Flutter bar on Android', (WidgetTester tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    int? selected;
    await tester.pumpWidget(_bar(onItemSelected: (int i) => selected = i));

    expect(find.text('[Inicio]'), findsOneWidget);
    expect(find.byType(UiKitView), findsNothing);
    await tester.tap(find.text('Buscar'));
    expect(selected, 1);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets(
    'falls back to Flutter on iOS without Liquid Glass when required',
    (WidgetTester tester) async {
      debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
      NativeNavigationCapabilities.debugCurrent =
          const NativeNavigationCapabilities();
      await tester.pumpWidget(
        MaterialApp(
          home: NativeNavigationBar(
            items: _items,
            selectedIndex: 0,
            onItemSelected: (_) {},
            requireLiquidGlass: true,
            customBuilder: (_, _, _, _) => const Text('flutter bar'),
          ),
        ),
      );
      expect(find.text('flutter bar'), findsOneWidget);
      expect(find.byType(UiKitView), findsNothing);
      debugDefaultTargetPlatformOverride = null;
    },
  );

  test('encodes items, selection and action for the Swift bridge', () async {
    final Map<String, Object?> config = jsonDecode(
      await navigationConfigJson(
        items: _items,
        selectedIndex: 1,
        action: const NativeNavigationAction(
          label: 'Nuevo',
          icon: NativeNavigationIcon.add,
          backgroundColor: Color(0xFF2563EB),
        ),
      ),
    ) as Map<String, Object?>;

    expect(config['selected'], 1);
    expect(config['items'], <Object?>[
      <String, Object?>{'label': 'Inicio', 'icon': 'house', 'image': null},
      <String, Object?>{
        'label': 'Buscar',
        'icon': 'magnifyingglass',
        'image': null,
      },
    ]);
    expect(config['action'], <String, Object?>{
      'label': 'Nuevo',
      'icon': 'plus',
      'image': null,
      'color': 0xFF2563EB,
    });
  });

  test('sends image icons as base64 PNG', () async {
    final Uint8List bytes = Uint8List.fromList(<int>[1, 2, 3]);
    final Map<String, Object?> config = jsonDecode(
      await navigationConfigJson(
        items: <NativeNavigationItem>[
          NativeNavigationItem(label: 'Café', iconBytes: bytes),
        ],
        selectedIndex: 0,
      ),
    ) as Map<String, Object?>;
    final Map<String, Object?> item =
        (config['items']! as List<Object?>).single! as Map<String, Object?>;
    expect(item['icon'], isNull);
    expect(base64Decode(item['image']! as String), bytes);
  });

  testWidgets('shows the figure as Flutter text without native support', (
    WidgetTester tester,
  ) async {
    for (final String text in <String>['50 L', '51 L']) {
      await tester.pumpWidget(
        MaterialApp(home: NativeNumericText(text, value: 50)),
      );
      expect(find.text(text), findsOneWidget);
      expect(find.byType(UiKitView), findsNothing);
    }
  });

  test('encodes the figure with its scaled style for the Swift bridge', () {
    final Map<String, Object?> config = jsonDecode(
      numericTextConfigJson(
        text: '8,4 km/L',
        value: 8.4,
        style: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.5,
          color: Color(0xFF2563EB),
        ),
        textScaler: const TextScaler.linear(1.5),
        fontAsset: 'assets/fonts/Font.ttf',
      ),
    ) as Map<String, Object?>;

    expect(config.remove('baseline'), greaterThan(0));
    expect(config, <String, Object?>{
      'text': '8,4 km/L',
      'value': 8.4,
      'fontAsset': 'assets/fonts/Font.ttf',
      'fontSize': 24,
      'fontWeight': 600,
      'letterSpacing': -0.5,
      'color': 0xFF2563EB,
    });
  });
}
