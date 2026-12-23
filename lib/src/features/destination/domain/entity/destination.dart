import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/entities/measures.dart';
import 'package:roadway/src/core/entities/photo.dart';
import 'package:roadway/src/core/geo/map_viewport.dart';

/// A place worth driving to, measured from the traveller's home.
final class Destination extends Equatable {
  const Destination({
    required this.id,
    required this.name,
    required this.region,
    required this.position,
    required this.photo,
    required this.distance,
    required this.drive,
    required this.summary,
    this.gallery = const <Photo>[],
  });

  final String id;
  final String name;

  /// Province, state or department, shown after the name.
  final String region;
  final GeoPoint position;
  final Photo photo;

  /// Road distance from the traveller's home.
  final Kilometers distance;

  /// Driving time without stops.
  final Duration drive;
  final String summary;

  /// More photos of the place, after [photo].
  final List<Photo> gallery;

  /// The cover first, then the gallery.
  List<Photo> get photos => <Photo>[photo, ...gallery];

  @override
  List<Object?> get props => <Object?>[
    id,
    name,
    region,
    position,
    photo,
    distance,
    drive,
    summary,
    gallery,
  ];
}
