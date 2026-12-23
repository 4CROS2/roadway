import 'package:flutter/services.dart';

/// Touch feedback. The default goes through Flutter's own haptics; a native
/// implementation can replace it in the service locator.
abstract interface class Haptics {
  /// A light tick, for a selection or a press.
  void selection();

  /// A firmer tap, for confirming an action.
  void impact();
}

final class SystemHaptics implements Haptics {
  const SystemHaptics();

  @override
  void selection() => HapticFeedback.selectionClick();

  @override
  void impact() => HapticFeedback.lightImpact();
}
