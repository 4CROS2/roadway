import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:roadway_native_navigation/roadway_native_navigation.dart';
import 'package:roadway_native_navigation/src/messages.g.dart';
import 'package:roadway_native_navigation/src/native_navigation_bar.dart'
    show navigationActionData, navigationItemData;

const NativeNavigationItem home = NativeNavigationItem(
  label: 'Home',
  icon: NativeNavigationIcon.home,
);
const NativeNavigationItem search = NativeNavigationItem(
  label: 'Search',
  icon: NativeNavigationIcon.search,
);
const Key customBarKey = Key('custom-bar');
const String _pigeonPrefix = 'dev.flutter.pigeon.roadway_native_navigation';
const String capabilitiesChannel =
    '$_pigeonPrefix.NavigationCapabilitiesHostApi.getCapabilities';
const MessageCodec<Object?> codec = NavigationBarHostApi.pigeonChannelCodec;

TestDefaultBinaryMessenger get messenger =>
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

Widget customBar(
  BuildContext context,
  List<NativeNavigationItem> items,
  int selectedIndex,
  ValueChanged<int> onItemSelected,
) {
  return Row(
    key: customBarKey,
    children: <Widget>[
      for (int i = 0; i < items.length; i++)
        TextButton(
          onPressed: () => onItemSelected(i),
          child: Text(
            i == selectedIndex ? '[${items[i].label}]' : items[i].label,
          ),
        ),
    ],
  );
}

/// A call the widget sent to a native view through [NavigationBarHostApi].
typedef HostCall = ({String method, Object? argument});

/// Fakes the platform views system channel and the per-view Pigeon host API,
/// recording calls sent to every created native navigation view.
class FakeNativeViews {
  final List<NavigationBarConfig> created = <NavigationBarConfig>[];
  final List<HostCall> calls = <HostCall>[];
  final List<String> _channels = <String>[];

  /// Height the fake native bars report. Zero keeps the default estimate.
  double preferredHeight = 0;
  int? _lastId;

  NavigationBarConfig get lastConfig => created.last;

  void install() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, (
      MethodCall call,
    ) async {
      final Map<Object?, Object?>? args = call.arguments is Map
          ? call.arguments as Map<Object?, Object?>
          : null;
      switch (call.method) {
        case 'create':
          final int id = args!['id']! as int;
          created.add(
            codec.decodeMessage(
                  ByteData.sublistView(args['params']! as Uint8List),
                )!
                as NavigationBarConfig,
          );
          _mockHostApi(id);
          _lastId = id;
          return args['width'] == null ? null : 0;
        case 'resize':
          return <String, Object?>{
            'width': args!['width'],
            'height': args['height'],
          };
      }
      return null;
    });
  }

  void _mockHostApi(int id) {
    final String heightChannel =
        '$_pigeonPrefix.NavigationBarHostApi.getPreferredHeight.$id';
    _channels.add(heightChannel);
    messenger.setMockMessageHandler(
      heightChannel,
      (ByteData? message) async =>
          codec.encodeMessage(<Object?>[preferredHeight]),
    );

    for (final String method in <String>['setConfig', 'setSelectedIndex']) {
      final String channel = '$_pigeonPrefix.NavigationBarHostApi.$method.$id';
      _channels.add(channel);
      messenger.setMockMessageHandler(channel, (ByteData? message) async {
        final List<Object?> args =
            codec.decodeMessage(message)! as List<Object?>;
        calls.add((method: method, argument: args.single));
        return codec.encodeMessage(<Object?>[null]);
      });
    }
  }

  void uninstall() {
    messenger.setMockMethodCallHandler(SystemChannels.platform_views, null);
    for (final String channel in _channels) {
      messenger.setMockMessageHandler(channel, null);
    }
  }

  /// Simulates the last native view calling [NavigationBarFlutterApi.method]
  /// with [arguments].
  Future<void> sendFromNative(String method, [List<Object?>? arguments]) async {
    ByteData? reply;
    await messenger.handlePlatformMessage(
      '$_pigeonPrefix.NavigationBarFlutterApi.$method.$_lastId',
      codec.encodeMessage(arguments),
      (ByteData? data) => reply = data,
    );
    if (reply == null) throw MissingPluginException(method);
    final List<Object?> result = codec.decodeMessage(reply)! as List<Object?>;
    if (result.length > 1) {
      throw PlatformException(
        code: result[0]! as String,
        message: result[1] as String?,
      );
    }
  }
}

/// Answers [NavigationCapabilitiesHostApi.getCapabilities] with [reply]: a
/// [NavigationCapabilities], an error list or null.
void mockCapabilities(Object? Function() reply) {
  messenger.setMockMessageHandler(
    capabilitiesChannel,
    (ByteData? message) async => codec.encodeMessage(reply()),
  );
}

void mockCapabilityValues({
  bool liquidGlass = false,
  bool material3Expressive = false,
}) {
  mockCapabilities(
    () => <Object?>[
      NavigationCapabilities(
        liquidGlass: liquidGlass,
        material3Expressive: material3Expressive,
      ),
    ],
  );
}

Widget app(Widget child) {
  return Directionality(
    textDirection: TextDirection.ltr,
    child: Align(alignment: Alignment.bottomCenter, child: child),
  );
}

Future<Uint8List> pngBytes(int width, int height) async {
  final ui.PictureRecorder recorder = ui.PictureRecorder();
  Canvas(recorder).drawRect(
    Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
    Paint()..color = const Color(0xFF000000),
  );
  final ui.Image image = await recorder.endRecording().toImage(width, height);
  try {
    final ByteData data = (await image.toByteData(
      format: ui.ImageByteFormat.png,
    ))!;
    return data.buffer.asUint8List();
  } finally {
    image.dispose();
  }
}

void main() {
  late FakeNativeViews views;

  setUp(() {
    NativeNavigationCapabilities.debugReset();
    NativeNavigationBar.debugResetMeasuredHeights();
    views = FakeNativeViews()..install();
  });

  tearDown(() {
    views.uninstall();
    messenger.setMockMessageHandler(capabilitiesChannel, null);
  });

  group('asserts', () {
    NativeNavigationBar build({
      List<NativeNavigationItem> items = const <NativeNavigationItem>[home],
      int selectedIndex = 0,
      NativeNavigationBarBuilder? customBuilder,
      bool useNativeOnIOS = true,
      bool requireLiquidGlass = false,
      bool useNativeOnAndroid = true,
      bool requireMaterial3Expressive = false,
    }) {
      return NativeNavigationBar(
        items: items,
        selectedIndex: selectedIndex,
        onItemSelected: (_) {},
        customBuilder: customBuilder,
        useNativeOnIOS: useNativeOnIOS,
        requireLiquidGlass: requireLiquidGlass,
        useNativeOnAndroid: useNativeOnAndroid,
        requireMaterial3Expressive: requireMaterial3Expressive,
      );
    }

    test('reject empty items, more than five items and bad selection', () {
      expect(
        () => build(items: const <NativeNavigationItem>[]),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => build(items: List<NativeNavigationItem>.filled(6, home)),
        throwsAssertionError,
      );
      expect(() => build(selectedIndex: 1), throwsAssertionError);
    });

    test('require a customBuilder when native rendering is disabled', () {
      expect(() => build(useNativeOnIOS: false), throwsAssertionError);
      expect(() => build(useNativeOnAndroid: false), throwsAssertionError);
    });

    test('require a customBuilder as the design fallback', () {
      expect(() => build(requireLiquidGlass: true), throwsAssertionError);
      expect(
        () => build(requireMaterial3Expressive: true),
        throwsAssertionError,
      );
    });

    test('reject design requirements when native rendering is disabled', () {
      expect(
        () => build(
          customBuilder: customBar,
          useNativeOnIOS: false,
          requireLiquidGlass: true,
        ),
        throwsAssertionError,
      );
      expect(
        () => build(
          customBuilder: customBar,
          useNativeOnAndroid: false,
          requireMaterial3Expressive: true,
        ),
        throwsAssertionError,
      );
    });

    test('accept every valid flag combination', () {
      expect(build(), isNotNull);
      expect(build(customBuilder: customBar), isNotNull);
      expect(
        build(
          customBuilder: customBar,
          useNativeOnIOS: false,
          useNativeOnAndroid: false,
        ),
        isNotNull,
      );
      expect(
        build(
          customBuilder: customBar,
          requireLiquidGlass: true,
          requireMaterial3Expressive: true,
        ),
        isNotNull,
      );
    });
  });

  group('NativeNavigationItem', () {
    test('asserts that an icon source is provided exactly once', () {
      expect(() => NativeNavigationItem(label: 'Home'), throwsAssertionError);
      expect(
        () => NativeNavigationItem(
          label: 'Home',
          iconAsset: 'a.png',
          iconBytes: Uint8List(1),
        ),
        throwsAssertionError,
      );
    });

    test('compares items by value', () {
      final NativeNavigationItem a = NativeNavigationItem(
        label: 'Home',
        iconBytes: Uint8List.fromList(<int>[1, 2, 3]),
      );
      final NativeNavigationItem b = NativeNavigationItem(
        label: 'Home',
        iconBytes: Uint8List.fromList(<int>[1, 2, 3]),
      );

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a, isNot(home));
      expect(home.hashCode, home.hashCode);
    });

    test('serializes a built-in icon', () async {
      expect(
        await navigationItemData(home),
        NavigationItemData(label: 'Home', icon: NavigationIconData.home),
      );
    });

    test('serializes every built-in icon', () async {
      for (final NativeNavigationIcon icon in NativeNavigationIcon.values) {
        final NavigationItemData data = await navigationItemData(
          NativeNavigationItem(label: icon.name, icon: icon),
        );
        expect(data.icon?.name, icon.name);
      }
    });

    test('serializes supplied image bytes', () async {
      final NativeNavigationItem item = NativeNavigationItem(
        label: 'Home',
        iconBytes: Uint8List.fromList(<int>[137, 80, 78, 71]),
      );

      final NavigationItemData data = await navigationItemData(item);

      expect(data.label, 'Home');
      expect(data.iconBytes, <int>[137, 80, 78, 71]);
      expect(data.icon, isNull);
    });

    test('resizes asset icons to fit 25 logical pixels', () async {
      final Uint8List png = await pngBytes(100, 50);
      messenger.setMockMessageHandler('flutter/assets', (ByteData? key) async {
        return ByteData.sublistView(png);
      });
      addTearDown(
        () => messenger.setMockMessageHandler('flutter/assets', null),
      );
      const NativeNavigationItem item = NativeNavigationItem(
        label: 'Custom',
        iconAsset: 'assets/icons/custom.png',
      );

      final NavigationItemData data = await navigationItemData(item);
      final ui.Codec codec = await ui.instantiateImageCodec(data.iconBytes!);
      final ui.FrameInfo frame = await codec.getNextFrame();

      expect(frame.image.width, 25);
      expect(frame.image.height, 13);
      frame.image.dispose();
      codec.dispose();
    });
  });

  group('NativeNavigationCapabilities', () {
    test('reads capabilities from the platform and caches them', () async {
      int calls = 0;
      mockCapabilities(() {
        calls++;
        return <Object?>[
          NavigationCapabilities(liquidGlass: true, material3Expressive: true),
        ];
      });

      final NativeNavigationCapabilities first =
          await NativeNavigationCapabilities.current();
      await NativeNavigationCapabilities.current();

      expect(first.supportsLiquidGlass, isTrue);
      expect(first.supportsMaterial3Expressive, isTrue);
      expect(calls, 1);
    });

    test('reports nothing when the platform returns no value', () async {
      mockCapabilities(() => <Object?>[null]);

      final NativeNavigationCapabilities capabilities =
          await NativeNavigationCapabilities.current();

      expect(capabilities.supportsLiquidGlass, isFalse);
      expect(capabilities.supportsMaterial3Expressive, isFalse);
    });

    test('reports nothing when the platform fails', () async {
      mockCapabilities(() => <Object?>['boom', 'failed', null]);

      final NativeNavigationCapabilities capabilities =
          await NativeNavigationCapabilities.current();

      expect(capabilities.supportsLiquidGlass, isFalse);
    });

    test('reports nothing when the plugin is missing', () async {
      final NativeNavigationCapabilities capabilities =
          await NativeNavigationCapabilities.current();

      expect(capabilities.supportsMaterial3Expressive, isFalse);
    });
  });

  group('presentation', () {
    Widget bar({
      int selectedIndex = 0,
      ValueChanged<int>? onItemSelected,
      NativeNavigationBarBuilder? customBuilder,
      bool useNativeOnIOS = true,
      bool requireLiquidGlass = false,
      bool useNativeOnAndroid = true,
      bool requireMaterial3Expressive = false,
    }) {
      return app(
        NativeNavigationBar(
          items: const <NativeNavigationItem>[home, search],
          selectedIndex: selectedIndex,
          onItemSelected: onItemSelected ?? (_) {},
          customBuilder: customBuilder,
          useNativeOnIOS: useNativeOnIOS,
          requireLiquidGlass: requireLiquidGlass,
          useNativeOnAndroid: useNativeOnAndroid,
          requireMaterial3Expressive: requireMaterial3Expressive,
        ),
      );
    }

    double barHeight(WidgetTester tester) =>
        tester.getSize(find.byType(NativeNavigationBar)).height;

    testWidgets(
      'renders nothing on unsupported platforms without a customBuilder',
      (WidgetTester tester) async {
        await tester.pumpWidget(bar());

        expect(find.byType(AndroidView), findsNothing);
        expect(find.byType(UiKitView), findsNothing);
        expect(barHeight(tester), 0);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.linux),
    );

    testWidgets('renders the customBuilder on unsupported platforms', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(bar(customBuilder: customBar));

      expect(find.byKey(customBarKey), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets('renders a native UITabBar on iOS by default', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(bar(customBuilder: customBar));
      await tester.pumpAndSettle();

      expect(find.byType(UiKitView), findsOneWidget);
      expect(find.byKey(customBarKey), findsNothing);
      expect(barHeight(tester), 49);
      expect(views.lastConfig.selectedIndex, 0);
      expect(views.lastConfig.items, hasLength(2));
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('resizes to the height the native bar reports', (
      WidgetTester tester,
    ) async {
      views.preferredHeight = 62;

      await tester.pumpWidget(bar());
      expect(barHeight(tester), 49, reason: 'estimate before measuring');
      await tester.pumpAndSettle();

      expect(barHeight(tester), 62);
      expect(views.calls, isEmpty);

      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(bar());
      expect(barHeight(tester), 62, reason: 'later bars reuse the height');
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('renders the customBuilder when useNativeOnIOS is false', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        bar(customBuilder: customBar, useNativeOnIOS: false),
      );

      expect(find.byKey(customBarKey), findsOneWidget);
      expect(find.byType(UiKitView), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('renders the native UITabBar when Liquid Glass is available', (
      WidgetTester tester,
    ) async {
      mockCapabilityValues(liquidGlass: true);

      await tester.pumpWidget(
        bar(customBuilder: customBar, requireLiquidGlass: true),
      );
      expect(barHeight(tester), 49, reason: 'placeholder while resolving');
      await tester.pumpAndSettle();

      expect(find.byType(UiKitView), findsOneWidget);
      expect(find.byKey(customBarKey), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('falls back to the customBuilder without Liquid Glass', (
      WidgetTester tester,
    ) async {
      mockCapabilityValues();

      await tester.pumpWidget(
        bar(customBuilder: customBar, requireLiquidGlass: true),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(customBarKey), findsOneWidget);
      expect(find.byType(UiKitView), findsNothing);
      expect(views.created, isEmpty);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets('ignores requireMaterial3Expressive on iOS', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        bar(customBuilder: customBar, requireMaterial3Expressive: true),
      );
      await tester.pumpAndSettle();

      expect(find.byType(UiKitView), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

    testWidgets(
      'renders a classic native BottomNavigationView on Android by default',
      (WidgetTester tester) async {
        await tester.pumpWidget(bar());
        await tester.pumpAndSettle();

        expect(find.byType(AndroidView), findsOneWidget);
        expect(barHeight(tester), 80);
        expect(views.lastConfig.material3Expressive, isFalse);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets('renders the customBuilder when useNativeOnAndroid is false', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        bar(customBuilder: customBar, useNativeOnAndroid: false),
      );

      expect(find.byKey(customBarKey), findsOneWidget);
      expect(find.byType(AndroidView), findsNothing);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets('renders a Material 3 Expressive native bar when supported', (
      WidgetTester tester,
    ) async {
      mockCapabilityValues(material3Expressive: true);

      await tester.pumpWidget(
        bar(customBuilder: customBar, requireMaterial3Expressive: true),
      );
      expect(barHeight(tester), 64, reason: 'placeholder while resolving');
      await tester.pumpAndSettle();

      expect(find.byType(AndroidView), findsOneWidget);
      expect(barHeight(tester), 64);
      expect(views.lastConfig.material3Expressive, isTrue);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets(
      'falls back to the customBuilder without Material 3 Expressive',
      (WidgetTester tester) async {
        mockCapabilityValues();

        await tester.pumpWidget(
          bar(customBuilder: customBar, requireMaterial3Expressive: true),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(customBarKey), findsOneWidget);
        expect(find.byType(AndroidView), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets('passes items, selection and callback to the customBuilder', (
      WidgetTester tester,
    ) async {
      int? selected;
      await tester.pumpWidget(
        bar(
          selectedIndex: 1,
          onItemSelected: (int index) => selected = index,
          customBuilder: customBar,
          useNativeOnAndroid: false,
        ),
      );

      expect(find.text('Home'), findsOneWidget);
      expect(find.text('[Search]'), findsOneWidget);
      await tester.tap(find.text('Home'));
      expect(selected, 0);
    }, variant: TargetPlatformVariant.only(TargetPlatform.android));

    testWidgets(
      'recreates the native view when flags switch back from custom',
      (WidgetTester tester) async {
        await tester.pumpWidget(bar(customBuilder: customBar));
        await tester.pumpAndSettle();
        expect(views.created, hasLength(1));

        await tester.pumpWidget(
          bar(customBuilder: customBar, useNativeOnAndroid: false),
        );
        expect(find.byKey(customBarKey), findsOneWidget);

        await tester.pumpWidget(
          bar(customBuilder: customBar, selectedIndex: 1),
        );
        await tester.pumpAndSettle();

        expect(views.created, hasLength(2));
        expect(views.lastConfig.selectedIndex, 1);
        expect(views.calls, isEmpty);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.android),
    );

    testWidgets('shows an ErrorWidget when an icon asset cannot be loaded', (
      WidgetTester tester,
    ) async {
      messenger.setMockMessageHandler('flutter/assets', (_) async => null);
      addTearDown(
        () => messenger.setMockMessageHandler('flutter/assets', null),
      );
      await tester.pumpWidget(
        app(
          NativeNavigationBar(
            items: const <NativeNavigationItem>[
              NativeNavigationItem(label: 'Home', iconAsset: 'missing.png'),
            ],
            selectedIndex: 0,
            onItemSelected: (_) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ErrorWidget), findsOneWidget);
    }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));
  });

  group('live updates', () {
    final TargetPlatformVariant ios = TargetPlatformVariant.only(
      TargetPlatform.iOS,
    );

    Widget buildBar(List<NativeNavigationItem> items, int selectedIndex) {
      return app(
        NativeNavigationBar(
          items: items,
          selectedIndex: selectedIndex,
          onItemSelected: (_) {},
        ),
      );
    }

    testWidgets('sends new items to the native view when one is added', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(buildBar(<NativeNavigationItem>[home], 0));
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        buildBar(<NativeNavigationItem>[home, search], 1),
      );
      await tester.pumpAndSettle();

      expect(views.calls, hasLength(1));
      expect(views.calls.single.method, 'setConfig');
      final NavigationBarConfig config =
          views.calls.single.argument! as NavigationBarConfig;
      expect(config.selectedIndex, 1);
      expect(config.items, hasLength(2));
    }, variant: ios);

    testWidgets('detects items added to the same list instance', (
      WidgetTester tester,
    ) async {
      final List<NativeNavigationItem> items = <NativeNavigationItem>[home];
      await tester.pumpWidget(buildBar(items, 0));
      await tester.pumpAndSettle();

      items.add(search);
      await tester.pumpWidget(buildBar(items, 0));
      await tester.pumpAndSettle();

      expect(views.calls.map((HostCall c) => c.method), <String>['setConfig']);
    }, variant: ios);

    testWidgets('only updates the selection when items are unchanged', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        buildBar(<NativeNavigationItem>[home, search], 0),
      );
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        buildBar(<NativeNavigationItem>[home, search], 1),
      );
      await tester.pumpAndSettle();

      expect(views.calls, hasLength(1));
      expect(views.calls.single.method, 'setSelectedIndex');
      expect(views.calls.single.argument, 1);
    }, variant: ios);

    testWidgets('creates the view with items changed before it existed', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(buildBar(<NativeNavigationItem>[home], 0));
      await tester.pumpWidget(
        buildBar(<NativeNavigationItem>[home, search], 0),
      );
      await tester.pumpAndSettle();

      expect(views.created, hasLength(1));
      expect(views.lastConfig.items, hasLength(2));
      expect(views.calls, isEmpty);
    }, variant: ios);
  });

  group('native callbacks', () {
    final TargetPlatformVariant android = TargetPlatformVariant.only(
      TargetPlatform.android,
    );

    Future<List<int>> pumpNative(WidgetTester tester) async {
      final List<int> selections = <int>[];
      await tester.pumpWidget(
        app(
          NativeNavigationBar(
            items: const <NativeNavigationItem>[home, search],
            selectedIndex: 0,
            onItemSelected: selections.add,
          ),
        ),
      );
      await tester.pumpAndSettle();
      return selections;
    }

    testWidgets('forwards native selections to onItemSelected', (
      WidgetTester tester,
    ) async {
      final List<int> selections = await pumpNative(tester);

      await views.sendFromNative('onItemSelected', <Object?>[1]);

      expect(selections, <int>[1]);
    }, variant: android);

    testWidgets('rejects invalid native selections', (
      WidgetTester tester,
    ) async {
      final List<int> selections = await pumpNative(tester);

      expect(
        views.sendFromNative('onItemSelected', <Object?>[5]),
        throwsA(
          isA<PlatformException>().having(
            (PlatformException e) => e.code,
            'code',
            'invalid-selection',
          ),
        ),
      );
      expect(selections, isEmpty);
    }, variant: android);

    testWidgets('stops receiving native events once disposed', (
      WidgetTester tester,
    ) async {
      final List<int> selections = await pumpNative(tester);

      await tester.pumpWidget(const SizedBox());

      expect(
        views.sendFromNative('onItemSelected', <Object?>[1]),
        throwsA(isA<MissingPluginException>()),
      );
      expect(selections, isEmpty);
    }, variant: android);

    testWidgets('forwards native action presses to onActionPressed', (
      WidgetTester tester,
    ) async {
      int presses = 0;
      await tester.pumpWidget(
        app(
          NativeNavigationBar(
            items: const <NativeNavigationItem>[home, search],
            selectedIndex: 0,
            onItemSelected: (_) {},
            action: const NativeNavigationAction(
              label: 'Add',
              icon: NativeNavigationIcon.add,
            ),
            onActionPressed: () => presses++,
          ),
        ),
      );
      await tester.pumpAndSettle();

      await views.sendFromNative('onActionPressed');

      expect(presses, 1);
    }, variant: android);
  });

  group('action', () {
    final TargetPlatformVariant ios = TargetPlatformVariant.only(
      TargetPlatform.iOS,
    );
    const NativeNavigationAction add = NativeNavigationAction(
      label: 'Add',
      icon: NativeNavigationIcon.add,
      backgroundColor: Color(0xFF2CA3F3),
    );

    Widget buildBar({NativeNavigationAction? action}) {
      return app(
        NativeNavigationBar(
          items: const <NativeNavigationItem>[home, search],
          selectedIndex: 0,
          onItemSelected: (_) {},
          action: action,
          onActionPressed: action == null ? null : () {},
        ),
      );
    }

    test('requires action and onActionPressed together', () {
      expect(
        () => NativeNavigationBar(
          items: const <NativeNavigationItem>[home],
          selectedIndex: 0,
          onItemSelected: (_) {},
          action: add,
        ),
        throwsAssertionError,
      );
      expect(
        () => NativeNavigationBar(
          items: const <NativeNavigationItem>[home],
          selectedIndex: 0,
          onItemSelected: (_) {},
          onActionPressed: () {},
        ),
        throwsAssertionError,
      );
    });

    test('compares actions by value, including the color', () {
      expect(
        add,
        const NativeNavigationAction(
          label: 'Add',
          icon: NativeNavigationIcon.add,
          backgroundColor: Color(0xFF2CA3F3),
        ),
      );
      expect(
        add,
        isNot(
          const NativeNavigationAction(
            label: 'Add',
            icon: NativeNavigationIcon.add,
          ),
        ),
      );
    });

    testWidgets('sends the action in the creation params', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(buildBar(action: add));
      await tester.pumpAndSettle();

      expect(
        views.lastConfig.action,
        NavigationActionData(
          label: 'Add',
          icon: NavigationIconData.add,
          backgroundColor: 0xFF2CA3F3,
        ),
      );
      expect(views.lastConfig.action, await navigationActionData(add));
    }, variant: ios);

    testWidgets('omits the action when none is provided', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(buildBar());
      await tester.pumpAndSettle();

      expect(views.lastConfig.action, isNull);
    }, variant: ios);

    testWidgets('updates the native view when the action changes', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(buildBar());
      await tester.pumpAndSettle();

      await tester.pumpWidget(buildBar(action: add));
      await tester.pumpAndSettle();

      expect(views.calls.map((HostCall c) => c.method), <String>['setConfig']);
      final NavigationBarConfig config =
          views.calls.single.argument! as NavigationBarConfig;
      expect(config.action?.label, 'Add');
    }, variant: ios);
  });
}
