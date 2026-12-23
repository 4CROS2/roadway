import 'dart:ffi';

import 'package:objective_c/objective_c.dart' as objc;

typedef _Object = Pointer<objc.ObjCObjectImpl>;
typedef _Selector = Pointer<objc.ObjCSelector>;

/// Direct calls into the plugin's Swift `RoadwayNavigationBridge` over FFI,
/// through the Objective-C runtime: no method channels, no generated
/// messages. Flutter runs Dart on the iOS main thread, so the calls are
/// synchronous and safe for UIKit.
///
/// iOS only: the class does not exist anywhere else.
abstract final class NavigationBridge {
  static final _Object _class = objc.getClass('RoadwayNavigationBridge');

  static final _Selector _supportsLiquidGlass = objc.registerName(
    'supportsLiquidGlass',
  );
  static final _Selector _configure = objc.registerName('configureView:json:');
  static final _Selector _select = objc.registerName('selectInView:index:');
  static final _Selector _preferredHeight = objc.registerName(
    'preferredHeightOfView:',
  );
  static final _Selector _listen = objc.registerName('listenToView:callback:');

  static final bool Function(_Object, _Selector) _sendBool = objc.msgSendPointer
      .cast<NativeFunction<Bool Function(_Object, _Selector)>>()
      .asFunction();

  static final _Object Function(_Object, _Selector, int, _Object)
  _sendIntObject = objc.msgSendPointer
      .cast<
        NativeFunction<_Object Function(_Object, _Selector, Int64, _Object)>
      >()
      .asFunction();

  static final void Function(_Object, _Selector, int, int) _sendIntInt = objc
      .msgSendPointer
      .cast<NativeFunction<Void Function(_Object, _Selector, Int64, Int64)>>()
      .asFunction();

  static final double Function(_Object, _Selector, int) _sendIntDouble = objc
      .msgSendPointer
      .cast<NativeFunction<Double Function(_Object, _Selector, Int64)>>()
      .asFunction();

  static bool supportsLiquidGlass() => _sendBool(_class, _supportsLiquidGlass);

  /// Applies a JSON config to the bar of [view]. Returns null on success, or
  /// the reason the native side rejected it.
  static String? configure(int view, String json) {
    final objc.NSString text = json.toNSString();
    final _Object result = _sendIntObject(
      _class,
      _configure,
      view,
      text.ref.pointer,
    );
    if (result == nullptr) return null;
    return objc.NSString.fromPointer(
      result,
      retain: true,
      release: true,
    ).toDartString();
  }

  static void select(int view, int index) =>
      _sendIntInt(_class, _select, view, index);

  static double preferredHeight(int view) =>
      _sendIntDouble(_class, _preferredHeight, view);

  /// Routes the bar's events to [callback], a `NativeCallable.listener`
  /// receiving `(event, index)`; null stops them.
  static void listen(
    int view,
    NativeCallable<Void Function(Int64, Int64)>? callback,
  ) =>
      _sendIntInt(_class, _listen, view, callback?.nativeFunction.address ?? 0);
}

/// Event codes the Swift bridge sends.
abstract final class NavigationBridgeEvent {
  static const int itemSelected = 0;
  static const int actionPressed = 1;
}
