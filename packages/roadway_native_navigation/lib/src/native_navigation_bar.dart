import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import 'messages.g.dart';
import 'native_navigation_capabilities.dart';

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
}

/// Builds a Flutter navigation bar used instead of the native control.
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

class NativeNavigationBar extends StatefulWidget {
  NativeNavigationBar({
    super.key,
    required this.items,
    required this.selectedIndex,
    required this.onItemSelected,
    this.action,
    this.onActionPressed,
    this.customBuilder,
    this.useNativeOnIOS = true,
    this.requireLiquidGlass = false,
    this.useNativeOnAndroid = true,
    this.requireMaterial3Expressive = false,
  }) : assert(items.isNotEmpty, 'Native navigation requires at least one item'),
       assert(
         items.length <= 5,
         'Native navigation supports at most five items',
       ),
       assert(
         selectedIndex >= 0 && selectedIndex < items.length,
         'selectedIndex must identify an item',
       ),
       assert(
         (action == null) == (onActionPressed == null),
         'action and onActionPressed must be provided together',
       ),
       assert(
         useNativeOnIOS || customBuilder != null,
         'customBuilder is required when useNativeOnIOS is false',
       ),
       assert(
         !requireLiquidGlass || customBuilder != null,
         'customBuilder is required as the fallback when requireLiquidGlass '
         'is true',
       ),
       assert(
         !requireLiquidGlass || useNativeOnIOS,
         'requireLiquidGlass has no effect when useNativeOnIOS is false',
       ),
       assert(
         useNativeOnAndroid || customBuilder != null,
         'customBuilder is required when useNativeOnAndroid is false',
       ),
       assert(
         !requireMaterial3Expressive || customBuilder != null,
         'customBuilder is required as the fallback when '
         'requireMaterial3Expressive is true',
       ),
       assert(
         !requireMaterial3Expressive || useNativeOnAndroid,
         'requireMaterial3Expressive has no effect when useNativeOnAndroid is '
         'false',
       );

  final List<NativeNavigationItem> items;
  final int selectedIndex;
  final ValueChanged<int> onItemSelected;

  /// Native circular button shown next to the bar. It is not rendered by
  /// [customBuilder]: a custom bar draws its own action.
  final NativeNavigationAction? action;

  /// Called when [action] is pressed.
  final VoidCallback? onActionPressed;

  /// Flutter bar rendered instead of the native control when native rendering
  /// is disabled or its required design is unavailable. Also used on
  /// platforms without a native implementation.
  final NativeNavigationBarBuilder? customBuilder;

  /// Renders a native `UITabBar` on iOS. When false, [customBuilder] is used.
  final bool useNativeOnIOS;

  /// Renders the native `UITabBar` only when it uses Liquid Glass (iOS 26+),
  /// falling back to [customBuilder] otherwise.
  final bool requireLiquidGlass;

  /// Renders a native `BottomNavigationView` on Android. When false,
  /// [customBuilder] is used.
  final bool useNativeOnAndroid;

  /// Renders the native `BottomNavigationView` with Material 3 Expressive only
  /// when supported (Android 16+), falling back to [customBuilder] otherwise.
  final bool requireMaterial3Expressive;

  /// Clears the heights measured from native bars.
  @visibleForTesting
  static void debugResetMeasuredHeights() =>
      _NativeNavigationBarState._measuredHeights.clear();

  @override
  State<NativeNavigationBar> createState() => _NativeNavigationBarState();
}

/// Platform and design a native bar was created with.
typedef _NativeDesign = ({TargetPlatform platform, bool expressive});

class _NativeNavigationBarState extends State<NativeNavigationBar>
    implements NavigationBarFlutterApi {
  /// Heights reported by native bars, shared so later bars start at the
  /// right size instead of the default estimate.
  static final Map<_NativeDesign, double> _measuredHeights =
      <_NativeDesign, double>{};

  /// Design of the native view being built, used to cache its height.
  _NativeDesign? _design;

  /// Id of the native view the Pigeon APIs are scoped to, once created.
  int? _viewId;
  NavigationBarHostApi? _hostApi;

  /// Loaded lazily, only when the native view is about to be created.
  Future<NavigationBarConfig>? _config;

  /// Snapshot of the items last sent to the native view. Kept as a copy so
  /// in-place mutations of [NativeNavigationBar.items] are also detected.
  late List<NativeNavigationItem> _items;

  /// Discards stale item updates when several arrive before icons finish
  /// loading.
  int _itemsGeneration = 0;
  bool _itemsUpdatePending = false;

  @override
  void initState() {
    super.initState();
    _items = List<NativeNavigationItem>.of(widget.items);
  }

  @override
  void didUpdateWidget(covariant NativeNavigationBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.useNativeOnIOS != widget.useNativeOnIOS ||
        oldWidget.requireLiquidGlass != widget.requireLiquidGlass ||
        oldWidget.useNativeOnAndroid != widget.useNativeOnAndroid ||
        oldWidget.requireMaterial3Expressive !=
            widget.requireMaterial3Expressive) {
      // The presentation may change: a new platform view reads a fresh config.
      _detachView();
      _items = List<NativeNavigationItem>.of(widget.items);
      _itemsGeneration++;
      _itemsUpdatePending = false;
      _config = null;
      return;
    }
    if (!listEquals(_items, widget.items) ||
        oldWidget.action != widget.action) {
      _items = List<NativeNavigationItem>.of(widget.items);
      _updateItems();
    } else if (oldWidget.selectedIndex != widget.selectedIndex &&
        !_itemsUpdatePending) {
      // A pending item update already carries the latest selected index.
      final NavigationBarHostApi? hostApi = _hostApi;
      if (hostApi != null) {
        _send(hostApi.setSelectedIndex(widget.selectedIndex));
      }
    }
  }

  void _updateItems() {
    final int generation = ++_itemsGeneration;
    final NavigationBarHostApi? hostApi = _hostApi;
    if (hostApi == null) {
      // The platform view does not exist yet: create it with the new items.
      _config = null;
      return;
    }

    _itemsUpdatePending = true;
    _loadConfig().then((NavigationBarConfig config) {
      if (!mounted || generation != _itemsGeneration) return;
      _itemsUpdatePending = false;
      _send(hostApi.setConfig(config));
    });
  }

  /// Reports native failures without breaking the widget, like an unawaited
  /// call that the platform rejected.
  void _send(Future<void> call) {
    unawaited(
      call.catchError((Object error, StackTrace stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'roadway_native_navigation',
            context: ErrorDescription(
              'while updating the native navigation bar',
            ),
          ),
        );
      }),
    );
  }

  @override
  void dispose() {
    _detachView();
    super.dispose();
  }

  void _onPlatformViewCreated(int viewId) {
    _detachView();
    final String suffix = '$viewId';
    NavigationBarFlutterApi.setUp(this, messageChannelSuffix: suffix);
    final NavigationBarHostApi hostApi = NavigationBarHostApi(
      messageChannelSuffix: suffix,
    );
    _hostApi = hostApi;
    _viewId = viewId;
    _measureHeight(hostApi, viewId);
  }

  /// Asks the native bar for the height its content needs, such as the taller
  /// floating Liquid Glass bar, and resizes to it.
  void _measureHeight(NavigationBarHostApi hostApi, int viewId) {
    final _NativeDesign? design = _design;
    if (design == null) return;
    _send(
      hostApi.getPreferredHeight().then((double height) {
        if (!mounted || _viewId != viewId || height <= 0) return;
        if (_measuredHeights[design] == height) return;
        setState(() => _measuredHeights[design] = height);
      }),
    );
  }

  void _detachView() {
    final int? viewId = _viewId;
    if (viewId != null) {
      NavigationBarFlutterApi.setUp(null, messageChannelSuffix: '$viewId');
    }
    _viewId = null;
    _hostApi = null;
  }

  @override
  void onActionPressed() {
    widget.onActionPressed?.call();
  }

  @override
  void onItemSelected(int index) {
    if (index < 0 || index >= widget.items.length) {
      throw PlatformException(
        code: 'invalid-selection',
        message: 'The native navigation item index is invalid.',
      );
    }
    widget.onItemSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final TargetPlatform platform = defaultTargetPlatform;
    final bool isIOS = platform == TargetPlatform.iOS;
    if (!isIOS && platform != TargetPlatform.android) {
      return widget.customBuilder == null
          ? const SizedBox.shrink()
          : _buildCustom(context);
    }

    final bool useNative = isIOS
        ? widget.useNativeOnIOS
        : widget.useNativeOnAndroid;
    if (!useNative) return _buildCustom(context);

    final bool requiresDesign = isIOS
        ? widget.requireLiquidGlass
        : widget.requireMaterial3Expressive;
    if (!requiresDesign) return _buildNative(platform, expressive: false);

    return FutureBuilder<NativeNavigationCapabilities>(
      future: NativeNavigationCapabilities.current(),
      builder:
          (
            BuildContext context,
            AsyncSnapshot<NativeNavigationCapabilities> snapshot,
          ) {
            final NativeNavigationCapabilities? capabilities = snapshot.data;
            if (capabilities == null) {
              return SizedBox(height: _heightFor(platform, !isIOS));
            }

            final bool supported = isIOS
                ? capabilities.supportsLiquidGlass
                : capabilities.supportsMaterial3Expressive;
            return supported
                ? _buildNative(platform, expressive: !isIOS)
                : _buildCustom(context);
          },
    );
  }

  Widget _buildCustom(BuildContext context) {
    return widget.customBuilder!(
      context,
      widget.items,
      widget.selectedIndex,
      widget.onItemSelected,
    );
  }

  Widget _buildNative(TargetPlatform platform, {required bool expressive}) {
    final _NativeDesign design = (platform: platform, expressive: expressive);
    _design = design;
    final double height = _heightFor(platform, expressive);
    final Future<NavigationBarConfig> config = _config ??= _loadConfig();
    return FutureBuilder<NavigationBarConfig>(
      // A new future must not reuse the previous snapshot's stale items.
      key: ObjectKey(config),
      future: config,
      builder:
          (BuildContext context, AsyncSnapshot<NavigationBarConfig> snapshot) {
            if (snapshot.hasError) return ErrorWidget(snapshot.error!);
            final NavigationBarConfig? loaded = snapshot.data;
            if (loaded == null) return SizedBox(height: height);

            final NavigationBarConfig params = NavigationBarConfig(
              items: loaded.items,
              selectedIndex: loaded.selectedIndex,
              action: loaded.action,
              material3Expressive: expressive,
            );
            return SizedBox(
              height: height,
              child: platform == TargetPlatform.android
                  ? AndroidView(
                      viewType: _viewType,
                      onPlatformViewCreated: _onPlatformViewCreated,
                      creationParams: params,
                      creationParamsCodec:
                          NavigationBarHostApi.pigeonChannelCodec,
                    )
                  : UiKitView(
                      viewType: _viewType,
                      onPlatformViewCreated: _onPlatformViewCreated,
                      creationParams: params,
                      creationParamsCodec:
                          NavigationBarHostApi.pigeonChannelCodec,
                    ),
            );
          },
    );
  }

  static double _heightFor(TargetPlatform platform, bool expressive) {
    return _measuredHeights[(platform: platform, expressive: expressive)] ??
        _nativeHeight(platform, expressive);
  }

  /// Estimated height until the native bar reports its own.
  static double _nativeHeight(TargetPlatform platform, bool expressive) {
    if (platform == TargetPlatform.iOS) return 49;
    return expressive ? 64 : 80;
  }

  /// Builds the native config. Its `material3Expressive` is set when the view
  /// is created; later updates ignore it.
  Future<NavigationBarConfig> _loadConfig() async {
    final NativeNavigationAction? action = widget.action;
    return NavigationBarConfig(
      items: await Future.wait(widget.items.map(navigationItemData)),
      selectedIndex: widget.selectedIndex,
      action: action == null ? null : await navigationActionData(action),
      material3Expressive: false,
    );
  }
}

/// Converts [item] to its Pigeon message, loading and resizing asset icons.
@visibleForTesting
Future<NavigationItemData> navigationItemData(NativeNavigationItem item) async {
  final Uint8List? bytes = item.iconBytes ?? await item._loadIconAsset();
  return NavigationItemData(
    label: item.label,
    icon: bytes == null ? _iconData(item.icon!) : null,
    iconBytes: bytes,
  );
}

/// Converts [action] to its Pigeon message, loading and resizing asset icons.
@visibleForTesting
Future<NavigationActionData> navigationActionData(
  NativeNavigationAction action,
) async {
  final NavigationItemData item = await navigationItemData(action);
  return NavigationActionData(
    label: item.label,
    icon: item.icon,
    iconBytes: item.iconBytes,
    backgroundColor: action.backgroundColor?.toARGB32(),
  );
}

NavigationIconData _iconData(NativeNavigationIcon icon) => switch (icon) {
  NativeNavigationIcon.home => NavigationIconData.home,
  NativeNavigationIcon.search => NavigationIconData.search,
  NativeNavigationIcon.favorites => NavigationIconData.favorites,
  NativeNavigationIcon.profile => NavigationIconData.profile,
  NativeNavigationIcon.add => NavigationIconData.add,
  NativeNavigationIcon.chart => NavigationIconData.chart,
  NativeNavigationIcon.group => NavigationIconData.group,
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
