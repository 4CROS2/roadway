import 'dart:io';

import 'package:roadway/src/core/ui/map/signs/toll_glb_builder.dart';

/// The 3D toll station the map places on the road, written once per run.
abstract final class TollModelFiles {
  /// Highest point of the model, in metres: the price goes above it.
  static const double roofHeight = TollGlbBuilder.roofHeight;

  static Future<Uri>? _uri;

  /// File URI of a .glb in metres, y up, traffic crossing it along +x (the
  /// same convention as `MapModel`). The middle lane is centred on the origin.
  static Future<Uri> uri() {
    final Future<Uri>? cached = _uri;
    if (cached != null) return cached;

    final Future<Uri> file = _write();
    _uri = file;
    // A failure is reported to whoever asked, and the next request retries.
    file.then<void>(
      (_) {},
      onError: (Object _) {
        if (identical(_uri, file)) _uri = null;
      },
    );
    return file;
  }

  static Future<Uri> _write() async {
    final Directory directory = Directory(
      '${Directory.systemTemp.path}/roadway-signs',
    );
    await directory.create(recursive: true);
    final File file = File('${directory.path}/toll.glb');
    await file.writeAsBytes(TollGlbBuilder().build(), flush: true);
    return file.uri;
  }
}
