/// Two-tone (duotone) icons for Roadway, drawn from the `RoadwayIcons` font.
///
/// ```dart
/// DuotoneIcon(RoadwayIcons.car, size: 28, color: Colors.teal)
/// ```
library;

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

part 'src/animated_duotone_icon.dart';
part 'src/duotone_icon.dart';
part 'src/duotone_icon_data.dart';
part 'src/roadway_icons.g.dart';

/// Font family of the icon font bundled with this package.
const String kRoadwayIconsFontFamily = 'RoadwayIcons';

/// Package that bundles [kRoadwayIconsFontFamily].
const String kRoadwayIconsFontPackage = 'roadway_icons';
