import 'dart:async';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/road_sign.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/map/signs/road_sign_sprites.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// The map's 3D sign for [kind], turned slightly so its thickness shows.
class RoadSignImage extends StatefulWidget {
  const RoadSignImage(this.kind, {super.key, this.size = 48, this.speedLimit});

  final RoadSignKind kind;
  final double size;
  final int? speedLimit;

  @override
  State<RoadSignImage> createState() => _RoadSignImageState();
}

class _RoadSignImageState extends State<RoadSignImage> {
  ui.Image? _image;
  bool _failed = false;
  bool? _dark;
  int _generation = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final bool dark = Theme.of(context).brightness == Brightness.dark;
    if (dark == _dark) return;
    _dark = dark;
    unawaited(_load());
  }

  @override
  void didUpdateWidget(covariant RoadSignImage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.kind != widget.kind ||
        oldWidget.speedLimit != widget.speedLimit) {
      unawaited(_load());
    }
  }

  Future<void> _load() async {
    final int generation = ++_generation;
    try {
      final MapSprite sprite = await RoadSignSprites.render(
        widget.kind,
        view: 1,
        dark: _dark!,
        speedLimit: widget.speedLimit,
      );
      final Completer<ui.Image> decoded = Completer<ui.Image>();
      ui.decodeImageFromPixels(
        sprite.rgba,
        sprite.width,
        sprite.height,
        ui.PixelFormat.rgba8888,
        decoded.complete,
      );
      final ui.Image image = await decoded.future;
      if (!mounted || generation != _generation) {
        image.dispose();
        return;
      }
      setState(() {
        _image?.dispose();
        _image = image;
        _failed = false;
      });
    } on Object catch (error) {
      debugPrint('RoadSignImage: could not draw ${widget.kind.name}: $error');
      if (mounted && generation == _generation) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _image?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: switch (_image) {
      final ui.Image image => RawImage(
        image: image,
        fit: BoxFit.contain,
        filterQuality: FilterQuality.medium,
      ),
      null when _failed => DuotoneIcon(
        RoadwayIcons.warningCircle,
        size: widget.size * 0.7,
        color: context.palette.fuel,
      ),
      null => null,
    },
  );
}
