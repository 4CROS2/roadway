import 'dart:convert';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'native_navigation_capabilities.dart';
import 'numeric_text_bridge.dart';

const String _viewType = 'roadway_native_navigation/numeric_text';

/// A one-line figure whose digits roll when it changes, with SwiftUI's own
/// `contentTransition(.numericText)` on iOS 16+. Elsewhere it is a plain
/// [Text] that changes without animating.
///
/// A Flutter [Text] always gives the size, the baseline and the semantics;
/// on iOS it is invisible and the SwiftUI text is drawn over it. Text wider
/// than the available space is scaled down.
///
/// Each one is a platform view: use it for the few figures that change in
/// front of the user, not for every number of a long list.
class NativeNumericText extends StatefulWidget {
  const NativeNumericText(
    this.text, {
    super.key,
    required this.value,
    this.style,
    this.fontAsset,
  });

  /// The formatted figure, with its symbol or unit.
  final String text;

  /// The figure itself: digits roll up when it grows and down when it drops.
  final num value;

  final TextStyle? style;

  /// Asset key of the font file behind [style], so SwiftUI draws the same
  /// one. Null uses the system font.
  final String? fontAsset;

  @override
  State<NativeNumericText> createState() => _NativeNumericTextState();
}

class _NativeNumericTextState extends State<NativeNumericText> {
  int? _viewId;
  String? _json;

  void _onPlatformViewCreated(int viewId) {
    if (!mounted) return;
    setState(() => _viewId = viewId);
    // The text may have changed while the view was being created.
    _send(viewId, _json!);
  }

  void _send(int viewId, String json) {
    final String? error = NumericTextBridge.update(viewId, json);
    if (error == null) return;
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: StateError(error),
        library: 'roadway_native_navigation',
        context: ErrorDescription('while updating a native numeric text'),
      ),
    );
  }

  /// Recomputes the config from the widget and its inherited style, and sends
  /// it when it changed.
  void _sync() {
    if (!NativeNavigationCapabilities.current.supportsNumericText) return;
    final TextStyle style = DefaultTextStyle.of(context).style
        .merge(widget.style)
        .merge(
          MediaQuery.boldTextOf(context)
              ? const TextStyle(fontWeight: FontWeight.bold)
              : null,
        );
    final String json = numericTextConfigJson(
      text: widget.text,
      value: widget.value,
      style: style,
      textScaler: MediaQuery.textScalerOf(context),
      fontAsset: widget.fontAsset,
    );
    if (json == _json) return;
    _json = json;
    if (_viewId case final int viewId) _send(viewId, json);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant NativeNumericText oldWidget) {
    super.didUpdateWidget(oldWidget);
    _sync();
  }

  @override
  Widget build(BuildContext context) {
    final Widget text = Text(
      widget.text,
      style: widget.style,
      maxLines: 1,
      softWrap: false,
    );
    final String? json = _json;
    return FittedBox(
      fit: BoxFit.scaleDown,
      alignment: AlignmentDirectional.centerStart,
      child: json == null
          ? text
          : Stack(
              clipBehavior: Clip.none,
              children: <Widget>[
                Opacity(
                  // Visible until the native text is there to replace it.
                  opacity: _viewId == null ? 1 : 0,
                  alwaysIncludeSemantics: true,
                  child: text,
                ),
                Positioned.fill(
                  child: ExcludeSemantics(
                    child: UiKitView(
                      viewType: _viewType,
                      hitTestBehavior: PlatformViewHitTestBehavior.transparent,
                      onPlatformViewCreated: _onPlatformViewCreated,
                      creationParams: json,
                      creationParamsCodec: const StringCodec(),
                    ),
                  ),
                ),
              ],
            ),
    );
  }
}

/// Encodes the figure and its resolved [style] as the JSON the Swift bridge
/// reads.
@visibleForTesting
String numericTextConfigJson({
  required String text,
  required num value,
  required TextStyle style,
  TextScaler textScaler = TextScaler.noScaling,
  String? fontAsset,
}) {
  final TextPainter painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: 1,
  )..layout();
  final double baseline = painter.computeDistanceToActualBaseline(
    TextBaseline.alphabetic,
  );
  painter.dispose();
  return jsonEncode(<String, Object?>{
    'text': text,
    'value': value.toDouble(),
    'fontAsset': fontAsset,
    'fontSize': textScaler.scale(style.fontSize ?? kDefaultFontSize),
    'fontWeight': (style.fontWeight ?? FontWeight.normal).value,
    'letterSpacing': style.letterSpacing ?? 0,
    'baseline': baseline,
    'color': (style.color ?? const Color(0xFF000000)).toARGB32(),
  });
}
