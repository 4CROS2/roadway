import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:roadway/src/core/entities/photo.dart';
import 'package:roadway/src/core/theme/roadway_palette.dart';
import 'package:roadway/src/core/ui/widgets/network_photo.dart';
import 'package:roadway/src/core/ui/widgets/pressable.dart';
import 'package:roadway/src/features/destination/presentation/cubit/photo_index_cubit.dart';
import 'package:roadway_icons/roadway_icons.dart';

/// The destination's photos as a swipeable cover. The first photo carries
/// [heroTag] (it flies in from the card); a tap opens the photo full screen.
class DestinationGallery extends StatefulWidget {
  const DestinationGallery({
    super.key,
    required this.photos,
    required this.place,
    this.heroTag,
  });

  final List<Photo> photos;

  /// The destination's name, for screen readers.
  final String place;
  final Object? heroTag;

  @override
  State<DestinationGallery> createState() => _DestinationGalleryState();
}

class _DestinationGalleryState extends State<DestinationGallery> {
  late final PageController _pages = PageController(
    initialPage: context.read<PhotoIndexCubit>().state,
  );

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  Future<void> _open(int index) async {
    final PhotoIndexCubit cubit = context.read<PhotoIndexCubit>();
    cubit.show(index);
    await Navigator.of(context, rootNavigator: true).push(
      PhotoViewerRoute(
        builder: (_) => BlocProvider<PhotoIndexCubit>.value(
          value: cubit,
          child: PhotoViewer(photos: widget.photos, place: widget.place),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final int count = widget.photos.length;
    return BlocListener<PhotoIndexCubit, int>(
      // The viewer moved on: land on the same photo when it closes.
      listener: (BuildContext context, int index) {
        if (_pages.hasClients && _pages.page?.round() != index) {
          _pages.jumpToPage(index);
        }
      },
      child: Stack(
        fit: StackFit.expand,
        children: <Widget>[
          PageView.builder(
            controller: _pages,
            itemCount: count,
            onPageChanged: context.read<PhotoIndexCubit>().show,
            itemBuilder: (BuildContext context, int index) => Pressable(
              onPressed: () => _open(index),
              pressedScale: 1,
              semanticLabel:
                  'Foto ${index + 1} de $count de ${widget.place}. '
                  'Toca para verla completa',
              child: NetworkPhoto(
                photo: widget.photos[index],
                heroTag: index == 0 ? widget.heroTag : null,
              ),
            ),
          ),
          if (count > 1)
            Positioned(
              right: 16,
              bottom: 16,
              child: IgnorePointer(
                child: Builder(
                  builder: (BuildContext context) {
                    final int index = context.watch<PhotoIndexCubit>().state;
                    return _Counter(index: index, count: count);
                  },
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Counter extends StatelessWidget {
  const _Counter({required this.index, required this.count});

  final int index;
  final int count;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const DuotoneIcon(
                RoadwayIcons.images,
                size: 15,
                color: Colors.white,
              ),
              const SizedBox(width: 6),
              Text(
                '${index + 1} / $count',
                style: context.textTheme.labelMedium!.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                  fontFeatures: const <FontFeature>[
                    FontFeature.tabularFigures(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Fades the viewer in over the page and scales it up slightly.
class PhotoViewerRoute extends PageRouteBuilder<void> {
  PhotoViewerRoute({required WidgetBuilder builder})
    : super(
        opaque: false,
        barrierColor: Colors.black,
        transitionDuration: const Duration(milliseconds: 260),
        reverseTransitionDuration: const Duration(milliseconds: 200),
        pageBuilder: (BuildContext context, _, _) => builder(context),
        transitionsBuilder:
            (
              BuildContext context,
              Animation<double> animation,
              _,
              Widget child,
            ) {
              final Animation<double> curved = CurvedAnimation(
                parent: animation,
                curve: Curves.easeOutCubic,
                reverseCurve: Curves.easeInCubic,
              );
              return FadeTransition(
                opacity: curved,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
                  child: child,
                ),
              );
            },
      );
}

/// The photos full screen on black: swipe between them, pinch or double-tap
/// to zoom. The photographer is credited under each photo.
class PhotoViewer extends StatefulWidget {
  const PhotoViewer({super.key, required this.photos, required this.place});

  final List<Photo> photos;
  final String place;

  @override
  State<PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<PhotoViewer> {
  late final PageController _pages = PageController(
    initialPage: context.read<PhotoIndexCubit>().state,
  );

  /// Swiping between photos only while the current one is not zoomed.
  bool _zoomed = false;

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final TextTheme text = context.textTheme;
    final int index = context.watch<PhotoIndexCubit>().state;
    final Photo photo = widget.photos[index];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.transparent,
      ),
      child: Scaffold(
        backgroundColor: Colors.black,
        body: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            PageView.builder(
              controller: _pages,
              physics: _zoomed
                  ? const NeverScrollableScrollPhysics()
                  : const BouncingScrollPhysics(),
              itemCount: widget.photos.length,
              onPageChanged: (int page) {
                setState(() => _zoomed = false);
                context.read<PhotoIndexCubit>().show(page);
              },
              itemBuilder: (BuildContext context, int page) => _ZoomablePhoto(
                photo: widget.photos[page],
                semanticLabel: 'Foto ${page + 1} de ${widget.place}',
                onZoomChanged: (bool zoomed) {
                  if (zoomed != _zoomed) setState(() => _zoomed = zoomed);
                },
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.topCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 4, 8, 0),
                  child: Row(
                    children: <Widget>[
                      Pressable(
                        onPressed: () => Navigator.of(context).pop(),
                        pressedScale: 0.9,
                        semanticLabel: 'Cerrar',
                        child: Container(
                          width: 44,
                          height: 44,
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.14),
                            shape: BoxShape.circle,
                          ),
                          child: const DuotoneIcon(
                            RoadwayIcons.close,
                            size: 20,
                            color: Colors.white,
                          ),
                        ),
                      ),
                      Expanded(
                        child: Text(
                          '${index + 1} de ${widget.photos.length}',
                          textAlign: TextAlign.center,
                          style: text.titleSmall!.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 44),
                    ],
                  ),
                ),
              ),
            ),
            SafeArea(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                  child: Text(
                    'Foto de ${photo.author} en Unsplash',
                    textAlign: TextAlign.center,
                    style: text.bodySmall!.copyWith(
                      color: Colors.white.withValues(alpha: 0.75),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ZoomablePhoto extends StatefulWidget {
  const _ZoomablePhoto({
    required this.photo,
    required this.semanticLabel,
    required this.onZoomChanged,
  });

  final Photo photo;
  final String semanticLabel;
  final ValueChanged<bool> onZoomChanged;

  @override
  State<_ZoomablePhoto> createState() => _ZoomablePhotoState();
}

class _ZoomablePhotoState extends State<_ZoomablePhoto>
    with SingleTickerProviderStateMixin {
  final TransformationController _transform = TransformationController();
  late final AnimationController _zoom = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
  );
  Animation<Matrix4>? _zoomTo;
  TapDownDetails? _doubleTap;

  static const double _doubleTapScale = 2.5;

  @override
  void initState() {
    super.initState();
    _zoom.addListener(() {
      if (_zoomTo case final Animation<Matrix4> to) _transform.value = to.value;
    });
    _transform.addListener(_reportZoom);
  }

  void _reportZoom() =>
      widget.onZoomChanged(_transform.value.getMaxScaleOnAxis() > 1.01);

  void _toggleZoom() {
    final Matrix4 end;
    if (_transform.value.getMaxScaleOnAxis() > 1.01) {
      end = Matrix4.identity();
    } else {
      final Offset focus = _doubleTap?.localPosition ?? Offset.zero;
      end = Matrix4.identity()
        ..translateByDouble(
          -focus.dx * (_doubleTapScale - 1),
          -focus.dy * (_doubleTapScale - 1),
          0,
          1,
        )
        ..scaleByDouble(_doubleTapScale, _doubleTapScale, 1, 1);
    }
    _zoomTo = Matrix4Tween(
      begin: _transform.value,
      end: end,
    ).animate(CurvedAnimation(parent: _zoom, curve: Curves.easeOutCubic));
    if (MediaQuery.disableAnimationsOf(context)) {
      _transform.value = end;
    } else {
      _zoom.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _zoom.dispose();
    _transform.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final double ratio = MediaQuery.devicePixelRatioOf(context);
    final double width = MediaQuery.sizeOf(context).width * ratio;
    final int request = width <= 800 ? 800 : (width <= 1200 ? 1200 : 1600);
    return GestureDetector(
      onDoubleTapDown: (TapDownDetails details) => _doubleTap = details,
      onDoubleTap: _toggleZoom,
      child: InteractiveViewer(
        transformationController: _transform,
        maxScale: 4,
        child: Center(
          child: Image.network(
            widget.photo.sized(request).toString(),
            fit: BoxFit.contain,
            semanticLabel: widget.semanticLabel,
            loadingBuilder:
                (BuildContext context, Widget child, ImageChunkEvent? event) {
                  if (event == null) return child;
                  return const CircularProgressIndicator.adaptive(
                    valueColor: AlwaysStoppedAnimation<Color>(Colors.white70),
                  );
                },
            frameBuilder:
                (
                  BuildContext context,
                  Widget child,
                  int? frame,
                  bool wasSynchronouslyLoaded,
                ) {
                  if (wasSynchronouslyLoaded) return child;
                  return AnimatedOpacity(
                    opacity: frame == null ? 0 : 1,
                    duration: const Duration(milliseconds: 300),
                    curve: Curves.easeOutCubic,
                    child: child,
                  );
                },
            errorBuilder: (_, _, _) => Text(
              'No pudimos cargar esta foto',
              style: context.textTheme.bodyMedium!.copyWith(
                color: Colors.white70,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
