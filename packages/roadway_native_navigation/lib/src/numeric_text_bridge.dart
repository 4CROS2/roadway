import 'dart:ffi';

import 'package:objective_c/objective_c.dart' as objc;

typedef _Object = Pointer<objc.ObjCObjectImpl>;
typedef _Selector = Pointer<objc.ObjCSelector>;

/// Direct calls into the plugin's Swift `RoadwayNumericTextBridge` over FFI,
/// like `NavigationBridge`. iOS only.
abstract final class NumericTextBridge {
  static final _Object _class = objc.getClass('RoadwayNumericTextBridge');

  static final _Selector _isSupported = objc.registerName('isSupported');
  static final _Selector _update = objc.registerName('updateView:json:');

  static final bool Function(_Object, _Selector) _sendBool = objc.msgSendPointer
      .cast<NativeFunction<Bool Function(_Object, _Selector)>>()
      .asFunction();

  static final _Object Function(_Object, _Selector, int, _Object)
  _sendIntObject = objc.msgSendPointer
      .cast<
        NativeFunction<_Object Function(_Object, _Selector, Int64, _Object)>
      >()
      .asFunction();

  static bool isSupported() => _sendBool(_class, _isSupported);

  /// Shows a JSON config in [view]. Returns null on success, or the reason
  /// the native side rejected it.
  static String? update(int view, String json) {
    final objc.NSString text = json.toNSString();
    final _Object result = _sendIntObject(
      _class,
      _update,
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
}
