import 'package:equatable/equatable.dart';

/// A photograph with its credit. Images come from Unsplash, whose terms ask
/// for the photographer to be named and linked wherever the photo is shown.
final class Photo extends Equatable {
  const Photo({
    required this.url,
    required this.author,
    required this.authorUrl,
    required this.placeholderArgb,
  });

  /// Base image URL; [sized] adds the width to request.
  final String url;
  final String author;
  final String authorUrl;

  /// Dominant color, shown while the image loads.
  final int placeholderArgb;

  /// The image at [width] physical pixels, cropped to [aspectRatio]
  /// (width / height) when given.
  Uri sized(int width, {double? aspectRatio}) {
    final Uri base = Uri.parse(url);
    return base.replace(
      queryParameters: <String, String>{
        ...base.queryParameters,
        'w': '$width',
        if (aspectRatio != null) ...<String, String>{
          'h': '${(width / aspectRatio).round()}',
          'fit': 'crop',
        },
        'q': '75',
        'auto': 'format',
      },
    );
  }

  @override
  List<Object?> get props => <Object?>[url, author, authorUrl, placeholderArgb];
}
