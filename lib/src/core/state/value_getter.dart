/// Returns a value: lets `copyWith` tell "set this to null" (a getter that
/// returns null) from "leave it" (no getter). Plain Dart, so cubits need not
/// import Flutter for it.
typedef ValueGetter<T> = T Function();
