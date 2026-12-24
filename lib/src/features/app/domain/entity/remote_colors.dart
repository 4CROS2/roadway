import 'dart:ui';

import 'package:equatable/equatable.dart';
import 'package:roadway/src/core/theme/map_colors.dart';

abstract class RemoteColors extends Equatable {
  const RemoteColors({
    required this.primaryColor,
    required this.primaryLightColor,
    required this.scaffoldBackgroundColor,
    required this.primaryTextColor,
    required this.secondaryTextColor,
    required this.map,
  });

  const RemoteColors.empty()
    : primaryColor = const Color(0xFFFFFFFF),
      primaryLightColor = const Color(0xFFFFFFFF),
      scaffoldBackgroundColor = const Color(0xFFFFFFFF),
      primaryTextColor = const Color(0xFF000000),
      secondaryTextColor = const Color(0xFF000000),
      map = MapColors.light;

  final Color primaryColor;
  final Color primaryLightColor;
  final Color scaffoldBackgroundColor;
  final Color primaryTextColor;
  final Color secondaryTextColor;

  /// The driving map's.
  final MapColors map;

  @override
  List<Object?> get props => [
    primaryColor,
    primaryLightColor,
    scaffoldBackgroundColor,
    primaryTextColor,
    secondaryTextColor,
    map,
  ];
}

class LightRemoteColors extends RemoteColors {
  const LightRemoteColors({
    required super.primaryColor,
    required super.primaryLightColor,
    required super.scaffoldBackgroundColor,
    required super.primaryTextColor,
    required super.secondaryTextColor,
    super.map = MapColors.light,
  });

  /// Until the remote colors load: the light palette, with a primary that
  /// reads on it.
  const LightRemoteColors.empty()
    : super(
        primaryColor: const Color(0xFF2458D8),
        primaryLightColor: const Color(0xFF5B8CFF),
        scaffoldBackgroundColor: const Color(0xFFF3F4F7),
        primaryTextColor: const Color(0xFF1A1D23),
        secondaryTextColor: const Color(0xFF5C6370),
        map: MapColors.light,
      );
}

class DarkRemoteColors extends RemoteColors {
  const DarkRemoteColors({
    required super.primaryColor,
    required super.primaryLightColor,
    required super.scaffoldBackgroundColor,
    required super.primaryTextColor,
    required super.secondaryTextColor,
    super.map = MapColors.dark,
  });

  /// Until the remote colors load: the dark palette, never a white flash.
  const DarkRemoteColors.empty()
    : super(
        primaryColor: const Color(0xFF5B8CFF),
        primaryLightColor: const Color(0xFF8FB0FF),
        scaffoldBackgroundColor: const Color(0xFF12161D),
        primaryTextColor: const Color(0xFFE8EBF0),
        secondaryTextColor: const Color(0xFF9AA3B2),
        map: MapColors.dark,
      );
}
