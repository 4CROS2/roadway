import 'dart:math' as math;

import 'package:roadway/src/core/entities/photo.dart';

/// Road photos for the login's cover, from Unsplash (credited on screen as
/// its terms ask).
const List<({Photo photo, String description})>
authCovers = <({Photo photo, String description})>[
  (
    photo: Photo(
      url: 'https://images.unsplash.com/photo-1500348285402-263ef1be48ee?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8NHx8d2luZGluZyUyMG1vdW50YWluJTIwcm9hZCUyMGNhcnxlbnwxfDF8fHwxNzk4MDYxMTk0fDA',
      author: 'Sergio R',
      authorUrl: 'https://unsplash.com/@scrawphoto?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFFD9D9D9,
    ),
    description: 'Carretera en zigzag entre montañas',
  ),
  (
    photo: Photo(
      url: 'https://images.unsplash.com/photo-1635965453398-121ed3ea7c24?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8MXx8d2luZGluZyUyMG1vdW50YWluJTIwcm9hZCUyMGNhcnxlbnwxfDF8fHwxNzk4MDYxMTk0fDA',
      author: 'Gidon Wessner',
      authorUrl: 'https://unsplash.com/@gidooon?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFF262626,
    ),
    description: 'Carretera de montaña con niebla',
  ),
  (
    photo: Photo(
      url: 'https://images.unsplash.com/photo-1494256463612-66a664fd17e8?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8NXx8d2luZGluZyUyMG1vdW50YWluJTIwcm9hZCUyMGNhcnxlbnwxfDF8fHwxNzk4MDYxMTk0fDA',
      author: 'David Talley',
      authorUrl: 'https://unsplash.com/@davidtalley?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFF0C2626,
    ),
    description: 'Curva cerrada en un bosque, vista aérea',
  ),
  (
    photo: Photo(
      url: 'https://images.unsplash.com/photo-1577573227105-fada53647c04?ixid=M3wxMDU2NjIzfDB8MXxzZWFyY2h8Nnx8d2luZGluZyUyMG1vdW50YWluJTIwcm9hZCUyMGNhcnxlbnwxfDF8fHwxNzk4MDYxMTk0fDA',
      author: 'Byron Johnson',
      authorUrl:
          'https://unsplash.com/@byronj?utm_source=roadway&utm_medium=referral',
      placeholderArgb: 0xFF262626,
    ),
    description: 'Carretera entre pinos, vista aérea',
  ),
];

/// The cover for this launch: picked once per app start, so it changes
/// between launches but not while the traveller moves between steps.
final ({Photo photo, String description}) authCover =
    authCovers[math.Random().nextInt(authCovers.length)];
