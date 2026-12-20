import 'package:flutter/foundation.dart';

/// A [ValueListenable] whose value is [_transform] of another one. It listens
/// only while it has listeners, so it never needs disposing.
final class MappedValueListenable<T, R> implements ValueListenable<R> {
  MappedValueListenable(this._source, this._transform);

  final ValueListenable<T> _source;
  final R Function(T value) _transform;

  @override
  R get value => _transform(_source.value);

  @override
  void addListener(VoidCallback listener) => _source.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _source.removeListener(listener);
}

extension ValueListenableMap<T> on ValueListenable<T> {
  ValueListenable<R> map<R>(R Function(T value) transform) =>
      MappedValueListenable<T, R>(this, transform);
}
