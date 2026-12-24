/// Lets one platform call through at a time. While one is on its way the next
/// frames are skipped, so a slow device drops frames instead of building up a
/// queue the map would play back late.
final class CallGate {
  bool _busy = false;

  bool get isOpen => !_busy;

  /// Runs [call] unless another is still going; returns whether it ran.
  /// [onError] gets what the call throws.
  bool run(
    Future<void> Function() call, {
    void Function(Object error)? onError,
  }) {
    if (_busy) return false;
    _busy = true;
    _finish(call, onError);
    return true;
  }

  Future<void> _finish(
    Future<void> Function() call,
    void Function(Object error)? onError,
  ) async {
    try {
      await call();
    } on Object catch (error) {
      onError?.call(error);
    } finally {
      _busy = false;
    }
  }
}
