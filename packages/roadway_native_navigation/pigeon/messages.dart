import 'package:pigeon/pigeon.dart';

// Interface between the Dart widget and the native navigation bars.
//
// After editing this file, regenerate the Dart, Kotlin and Swift sources with:
//   dart run pigeon --input pigeon/messages.dart

@ConfigurePigeon(
  PigeonOptions(
    dartPackageName: 'roadway_native_navigation',
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut:
        'android/src/main/kotlin/com/crossdev/roadway/roadway_native_navigation/Messages.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'com.crossdev.roadway.roadway_native_navigation',
      errorClassName: 'NativeNavigationError',
    ),
    swiftOut:
        'ios/roadway_native_navigation/Sources/roadway_native_navigation/Messages.g.swift',
    swiftOptions: SwiftOptions(errorClassName: 'NativeNavigationError'),
  ),
)
/// Icons bundled with the plugin: Material drawables on Android and SF
/// Symbols on iOS.
enum NavigationIconData { home, search, favorites, profile, add, chart, group }

/// A navigation item. Exactly one of [icon] or [iconBytes] is set.
class NavigationItemData {
  NavigationItemData({required this.label, this.icon, this.iconBytes});

  String label;
  NavigationIconData? icon;

  /// Encoded image (PNG) already resized to the bar icon size.
  Uint8List? iconBytes;
}

/// Circular button shown next to the bar. Exactly one of [icon] or
/// [iconBytes] is set.
class NavigationActionData {
  NavigationActionData({
    required this.label,
    this.icon,
    this.iconBytes,
    this.backgroundColor,
  });

  String label;
  NavigationIconData? icon;
  Uint8List? iconBytes;

  /// ARGB color. Null uses the platform accent color.
  int? backgroundColor;
}

/// Full state of a native navigation bar. Sent as the platform view creation
/// params and on every later item update.
class NavigationBarConfig {
  NavigationBarConfig({
    required this.items,
    required this.selectedIndex,
    this.action,
    required this.material3Expressive,
  });

  List<NavigationItemData> items;
  int selectedIndex;
  NavigationActionData? action;

  /// Android only. Read once, when the view is created.
  bool material3Expressive;
}

/// Native design capabilities of the current device.
class NavigationCapabilities {
  NavigationCapabilities({
    required this.liquidGlass,
    required this.material3Expressive,
  });

  bool liquidGlass;
  bool material3Expressive;
}

/// Plugin-wide calls from Dart to the platform.
@HostApi()
abstract class NavigationCapabilitiesHostApi {
  NavigationCapabilities getCapabilities();
}

/// Calls from Dart to one native navigation bar. Each platform view sets it
/// up with its view id as the message channel suffix.
@HostApi()
abstract class NavigationBarHostApi {
  /// Replaces the items, selection and action.
  void setConfig(NavigationBarConfig config);

  void setSelectedIndex(int index);

  /// Height in logical pixels the native bar needs to lay out its content,
  /// for example the taller floating Liquid Glass tab bar on iOS 26.
  double getPreferredHeight();
}

/// Events from one native navigation bar to Dart, scoped by view id like
/// [NavigationBarHostApi].
@FlutterApi()
abstract class NavigationBarFlutterApi {
  void onItemSelected(int index);

  void onActionPressed();
}
