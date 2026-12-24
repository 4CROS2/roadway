import 'package:flutter/widgets.dart';
import 'package:roadway/src/core/constants/fonts.dart';
import 'package:roadway_native_navigation/roadway_native_navigation.dart';

/// A figure in the app's font whose digits roll, as iOS does, when it
/// changes. See [NativeNumericText].
class NumericText extends StatelessWidget {
  const NumericText(this.text, {super.key, required this.value, this.style});

  /// The formatted figure, with its symbol or unit.
  final String text;

  /// The figure itself: decides whether the digits roll up or down.
  final num value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => NativeNumericText(
    text,
    value: value,
    style: style,
    fontAsset: AppFonts.lexend.asset,
  );
}
