## Unreleased

* **Breaking:** iOS only. The native `UITabBar` is driven over FFI (`package:objective_c`): Dart calls the Swift `RoadwayNavigationBridge` through the Objective-C runtime and receives taps through a `NativeCallable`. Pigeon and all platform channels are gone.
* **Breaking:** removed the Android `BottomNavigationView`; `customBuilder` is now required and renders the bar on Android and other platforms. Removed `useNativeOnAndroid`, `requireMaterial3Expressive` and `supportsMaterial3Expressive`.
* **Breaking:** `NativeNavigationCapabilities.current` is a synchronous getter.
* Add `NativeNavigationAction` and `onActionPressed`: a circular native button next to the bar (Liquid Glass on iOS 26+, `FloatingActionButton` on Android).
* Add `add`, `chart` and `group` built-in icons.
* Update native navigation items in place when `NativeNavigationBar.items` changes.
* Compare `NativeNavigationItem` instances by value.
* Add `customBuilder` to render a Flutter bar instead of the native control.
* Add `useNativeOnIOS` and `requireLiquidGlass` (iOS 26+) flags.
* Add `useNativeOnAndroid` and `requireMaterial3Expressive` (Android 16+) flags.
* Add `NativeNavigationCapabilities` to query Liquid Glass and Material 3 Expressive support.
* Assert invalid flag combinations.
* Upgrade Material Components for Android to 1.14.0.
* Fix a native view created with stale items when items changed during its creation.
* Replace the hand-written method channels with typed Pigeon APIs (`pigeon/messages.dart`), also used to encode the platform view creation params.
* **Breaking:** remove `NativeNavigationItem.toCreationParams`.
* Require Flutter 3.50 (Dart 3.14), Android Gradle Plugin 9.3.1 and Kotlin 2.4.20.

## 0.1.0

* Add native Android and iOS navigation bars driven by Flutter navigation state.
* Support PNG assets and image bytes for custom navigation icons.
* Replace Android system bitmap icons with scalable Material vectors.

## 0.0.1

* TODO: Describe initial release.
