import 'package:flutter/foundation.dart';

import 'navigation_bridge.dart';
import 'numeric_text_bridge.dart';

/// Native design capabilities of the current device.
@immutable
class NativeNavigationCapabilities {
  const NativeNavigationCapabilities({
    this.supportsLiquidGlass = false,
    this.supportsNumericText = false,
  });

  /// Whether the native iOS tab bar renders with Liquid Glass: iOS 26+, built
  /// with the iOS 26 SDK and without `UIDesignRequiresCompatibility` enabled.
  final bool supportsLiquidGlass;

  /// Whether SwiftUI can roll the digits of a figure: iOS 16+.
  final bool supportsNumericText;

  static NativeNavigationCapabilities? _current;

  /// The device's capabilities, read synchronously from the platform over
  /// FFI on first use and cached. Platforms without a native bar report none.
  static NativeNavigationCapabilities get current =>
      _current ??= defaultTargetPlatform == TargetPlatform.iOS && !kIsWeb
      ? NativeNavigationCapabilities(
          supportsLiquidGlass: NavigationBridge.supportsLiquidGlass(),
          supportsNumericText: NumericTextBridge.isSupported(),
        )
      : const NativeNavigationCapabilities();

  /// Overrides or clears the cached capabilities, for tests.
  @visibleForTesting
  static set debugCurrent(NativeNavigationCapabilities? value) =>
      _current = value;
}
