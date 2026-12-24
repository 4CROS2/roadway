/// Something on the road a driver is warned about, drawn as a 3D sign.
enum RoadSignKind {
  speedCamera('speed_camera', 'Cámara de velocidad'),
  police('police', 'Policía en la vía'),
  pothole('pothole', 'Hueco en la vía'),
  landslide('landslide', 'Derrumbe'),
  stopAndGo('stop_and_go', 'Pare y siga'),
  accident('accident', 'Accidente'),
  roadworks('roadworks', 'Obras en la vía'),
  closure('closure', 'Vía cerrada'),
  hazard('hazard', 'Peligro en la vía');

  const RoadSignKind(this.key, this.label);

  /// The API's name for it.
  final String key;
  final String label;

  /// What travellers can report; cameras come from map data.
  static List<RoadSignKind> get reportable => <RoadSignKind>[
    for (final RoadSignKind kind in values)
      if (kind != speedCamera) kind,
  ];

  static RoadSignKind fromKey(String? key) =>
      values.where((RoadSignKind kind) => kind.key == key).firstOrNull ??
      hazard;
}

/// How slow a stretch of road is.
enum JamLevel {
  /// Flowing, or without data.
  free,
  moderate,
  heavy,
  severe;

  static JamLevel fromKey(String? key) => switch (key) {
    'moderate' => moderate,
    'heavy' => heavy,
    'severe' => severe,
    _ => free,
  };
}
