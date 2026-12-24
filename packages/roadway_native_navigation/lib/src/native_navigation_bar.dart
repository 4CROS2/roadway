import 'dart:async';
import 'dart:convert';
import 'dart:ffi';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'native_navigation_capabilities.dart';
import 'navigation_bridge.dart';

const String _viewType = 'roadway_native_navigation/navigation_bar';
const int _customIconSize = 25;

enum NativeNavigationIcon {
  home,
  search,
  favorites,
  profile,
  add,
  chart,
  group,
  trips,
}

/// Builds the Flutter navigation bar used where the native one is not.
typedef NativeNavigationBarBuilder = Widget Function(
  BuildContext context,
  List<NativeNavigationItem> items,
  int selectedIndex,
  ValueChanged<int> onItemSelected,
);

class NativeNavigationItem {
  const NativeNavigationItem({
    required this.label,
    this.icon,
    this.iconAsset,
    this.iconBytes,
  }) : assert(
         icon != null || iconAsset != null || iconBytes != null,
         'Provide a native icon, Flutter asset, or image bytes.',
       ),
       assert(
         iconAsset == null || iconBytes == null,
         'Provide either an asset or image bytes, not both.',
       );

  final String label;
  final NativeNavigationIcon? icon;
  final String? iconAsset;
  final Uint8List? iconBytes;

  @override
  bool operator ==(Object other) {
    return other is NativeNavigationItem &&
        other.label == label &&
        other.icon == icon &&
        other.iconAsset == iconAsset &&
        listEquals(other.iconBytes, iconBytes);
  }

  @override
  int get hashCode => Object.hash(
    label,
    icon,
    iconAsset,
    iconBytes == null ? null : Object.hashAll(iconBytes!),
  );

  Future<Uint8List?> _loadIconAsset() async {
    final String? asset = iconAsset;
    if (asset == null) return null;

    final ByteData data = await rootBundle.load(asset);
    final Uint8List bytes = data.buffer.asUint8List(
      data.offsetInBytes,
      data.lengthInBytes,
    );
    return _resizeIcon(bytes);
  }
}

/// Circular button rendered natively next to the navigation bar, like the
/// iOS 26 search tab. It triggers an action instead of selecting an item.
class NativeNavigationAction extends NativeNavigationItem {
  const NativeNavigationAction({
    required super.label,
    super.icon,
    super.iconAsset,
    super.iconBytes,
    this.backgroundColor,
  });

  /// Button color. Defaults to the platform accent color.
  final Color? backgroundColor;

  @override
  bool operator ==(Object other) {
    return other is NativeNavigationAction &&
        super == other &&
        other.backgroundColor == backgroundColor;
  }

  @override
  int get hashCode => Object.hash(super.hashCode, backgroundColor);
}

/// A navigation bar that is the native `UITabBar` on iOS (Liquid Glass on
/// iOS 26+) and the Flutter bar from [customBuilder] everywhere else.
///
/// On iOS the bar is a platform view driven directly over FFI: Dart calls the
/// plugin's Swift bridge through the Objective-C runtime and receives taps
/// through a [NativeCallable], with no method channels.
class NativeNavigationBar extends StatefulWidget {
  const NativeNavigationBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onItemSelected,
    required this.customBuilder,
    this.action,
    this.onActionPressed,
    this.useNativeOnIOS = true,
    this.requireLiquidGlass = false,
  });

  final List<NativeNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;

  /// Native circular button shown next to the bar on iOS. It is not rendered
  /// by [customBuilder]: a custom bar draws its own action.
  final NativeNavigationAction? action;

  /// Called when [action] is pressed.
  final VoidCallback? onActionPressed;

  /// The Flutter bar used on Android and other platforms, and on iOS when the
  /// native bar is disabled or its required design is unavailable.
  final NativeNavigationBarBuilder customBuilder;

  /// Renders a native `UITabBar` on iOS. When false, [customBuilder] is used.
  final bool useNativeOnIOS;

  /// Renders the native `UITabBar` only when it uses Liquid Glass (iOS 26+),
  /// falling back to [customBuilder] otherwise.
  final bool requireLiquidGlass;

  /// Clears the height measured from the native bar.
  @visibleForTesting
  static void debugResetMeasuredHeight() =>
      _NativeNavigationBarState._measuredHeight = null;

  @override
  State<NativeNavigationBar> createState() => _NativeNavigationBarState();
}

class _NativeNavigationBarState extends State<NativeNavigationBar> {
  /// Height reported by the native bar, shared so later bars start at the
  /// right size instead of the estimate.
  static double? _measuredHeight;
  static const double _estimatedHeight = 49;

  int? _viewId;
  NativeCallable<Void Function(Int64, Int64)>? _events;

  /// JSON of the items and action, built once icons load.
  Future<String>? _config;
  late List<NativeNavigationItem> _items;
  int _generation = 0;
  Brightness? _brightness;

  bool get _native =>
      !kIsWeb &&
      defaultTargetPlatform == TargetPlatform.iOS &&
      widget.useNativeOnIOS &&
      (!widget.requireLiquidGlass ||
          NativeNavigationCapabilities.current.supportsLiquidGlass);

  @override
  void initState() {
    super.initState();
    _items = List<NativeNavigationItem>.of(widget.items);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Brightness brightness = Theme.of(context).brightness;
    if (_brightness == null) {
      _brightness = brightness;
      return;
    }
    if (brightness == _brightness) return;
    _brightness = brightness;
    _reconfigure();
  }

  void _reconfigure() {
    final int? viewId = _viewId;
    final int generation = ++_generation;
    final Future<String> config = _config = _encode();
    if (viewId == null) return;
    config.then((String json) {
      if (mounted && generation == _generation && _viewId == viewId) {
        _apply(viewId, json);
      }
    });
  }

  @override
  void didUpdateWidget(covariant NativeNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final int? viewId = _viewId;
    if (!listEquals(_items, widget.items) ||
        oldWidget.action != widget.action) {
      _items = List<NativeNavigationItem>.of(widget.items);
      final int generation = ++_generation;
      final Future<String> config = _config = _encode();
      if (viewId != null) {
        config.then((String json) {
          if (mounted && generation == _generation && _viewId == viewId) {
            _apply(viewId, json);
          }
        });
      }
    } else if (oldWidget.selectedIndex != widget.selectedIndex &&
        viewId != null) {
      NavigationBridge.select(viewId, widget.selectedIndex);
    }
  }

  @override
  void dispose() {
    _detach();
    super.dispose();
  }

  void _onPlatformViewCreated(int viewId) {
    _detach();
    _viewId = viewId;
    final NativeCallable<Void Function(Int64, Int64)> events =
        NativeCallable<Void Function(Int64, Int64)>.listener(_onEvent);
    _events = events;
    NavigationBridge.listen(viewId, events);
    final double height = NavigationBridge.preferredHeight(viewId);
    if (height > 0 && height != _measuredHeight) {
      setState(() => _measuredHeight = height);
    }
  }

  void _detach() {
    final int? viewId = _viewId;
    if (viewId != null) NavigationBridge.listen(viewId, null);
    _events?.close();
    _events = null;
    _viewId = null;
  }

  void _onEvent(int event, int index) {
    if (!mounted) return;
    switch (event) {
      case NavigationBridgeEvent.itemSelected
          when index >= 0 && index < widget.items.length:
        widget.onItemSelected(index);
      case NavigationBridgeEvent.actionPressed:
        widget.onActionPressed?.call();
    }
  }

  void _apply(int viewId, String json) {
    final String? error = NavigationBridge.configure(viewId, json);
    if (error == null) return;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: StateError(error),
        library: 'roadway_native_navigation',
        context: ErrorDescription('while updating the native navigation bar'),
      ),
    );
  }

  Future<String> _encode() => navigationConfigJson(
    items: widget.items,
    selectedIndex: widget.selectedIndex,
    action: widget.action,
    brightness: _brightness,
  );

  @override
  Widget build(BuildContext context) {
    if (!_native) {
      return widget.customBuilder(
        context,
        widget.items,
        widget.selectedIndex,
        widget.onItemSelected,
      );
    }
    final double height = _measuredHeight ?? _estimatedHeight;
    final Future<String> config = _config ??= _encode();
    return FutureBuilder<String>(
      // The view is created once, with the first config; later changes go
      // over FFI.
      future: config,
      initialData: null,
      builder: (BuildContext context, AsyncSnapshot<String> snapshot) {
        if (snapshot.hasError) return ErrorWidget(snapshot.error!);
        final String? json = snapshot.data;
        if (json == null && _viewId == null) return SizedBox(height: height);
        return SizedBox(
          height: height,
          child: UiKitView(
            viewType: _viewType,
            onPlatformViewCreated: _onPlatformViewCreated,
            creationParams: json,
            creationParamsCodec: const StringCodec(),
          ),
        );
      },
    );
  }
}

/// Encodes the bar's items, selection and action as the JSON the Swift bridge
/// reads, loading and resizing asset icons.
@visibleForTesting
Future<String> navigationConfigJson({
  required List<NativeNavigationItem> items,
  required int selectedIndex,
  NativeNavigationAction? action,
  Brightness? brightness,
}) async {
  Future<Map<String, Object?>> encode(NativeNavigationItem item) async {
    final Uint8List? bytes = item.iconBytes ?? await item._loadIconAsset();
    return <String, Object?>{
      'label': item.label,
      'icon': bytes == null ? _symbolName(item.icon!) : null,
      'image': bytes == null ? null : base64Encode(bytes),
    };
  }

  return jsonEncode(<String, Object?>{
    'items': await Future.wait(items.map(encode)),
    'selected': selectedIndex,
    // The app's theme, which may differ from the system's; null follows it.
    'style': brightness?.name,
    'action': action == null
        ? null
        : <String, Object?>{
            ...await encode(action),
            'color': action.backgroundColor?.toARGB32(),
          },
  });
}

/// SF Symbol for each bundled icon.
String _symbolName(NativeNavigationIcon icon) => switch (icon) {
  NativeNavigationIcon.home => 'house',
  NativeNavigationIcon.search => 'magnifyingglass',
  NativeNavigationIcon.favorites => 'star',
  NativeNavigationIcon.profile => 'person',
  NativeNavigationIcon.add => 'plus',
  NativeNavigationIcon.chart => 'chart.bar',
  NativeNavigationIcon.group => 'person.2',
  NativeNavigationIcon.trips => 'suitcase.rolling',
};

Future<Uint8List> _resizeIcon(Uint8List bytes) async {
  final ui.ImmutableBuffer buffer = await ui.ImmutableBuffer.fromUint8List(
    bytes,
  );
  final ui.ImageDescriptor descriptor = await ui.ImageDescriptor.encoded(
    buffer,
  );

  try {
    final double scale =
        _customIconSize / math.max(descriptor.width, descriptor.height);
    final ui.Codec codec = await descriptor.instantiateCodec(
      targetWidth: math.max(1, (descriptor.width * scale).round()),
      targetHeight: math.max(1, (descriptor.height * scale).round()),
    );

    try {
      final ui.FrameInfo frame = await codec.getNextFrame();
      try {
        final ByteData? resized = await frame.image.toByteData(
          format: ui.ImageByteFormat.png,
        );
        if (resized == null) {
          throw StateError('Unable to encode the custom navigation icon.');
        }
        return resized.buffer.asUint8List(
          resized.offsetInBytes,
          resized.lengthInBytes,
        );
      } finally {
        frame.image.dispose();
      }
    } finally {
      codec.dispose();
    }
  } finally {
    descriptor.dispose();
    buffer.dispose();
  }
}
