import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:roadway/src/core/ui/map/drive/gyro_look.dart';

/// Portrait and both landscapes: which way is up, in device axes.
const List<(double, double)> _orientations = <(double, double)>[
  (0, 1),
  (1, 0),
  (-1, 0),
];

GyroLook _held(double x, double y, double z) {
  final GyroLook look = GyroLook();
  for (int i = 0; i < 200; i++) {
    look.addGravity(x * 9.8, y * 9.8, z * 9.8);
  }
  return look;
}

/// Turns at [x], [y], [z] rad/s for half a second.
void _turn(GyroLook look, double x, double y, double z) {
  for (int i = 0; i < 30; i++) {
    look
      ..addRotation(x, y, z, 1 / 60)
      ..advance(1 / 60);
  }
}

void main() {
  test('turning the device right looks right, in any orientation', () {
    for (final (double x, double y) in _orientations) {
      final GyroLook look = _held(x, y, 0);
      // Clockwise seen from above is negative around up.
      _turn(look, -x, -y, 0);
      expect(look.yaw, inInclusiveRange(18, 30), reason: 'up is $x, $y');
      expect(look.pitch.abs(), lessThan(0.5));
    }
  });

  test('tilting the screen up looks up, in any orientation', () {
    for (final (double x, double y) in _orientations) {
      final GyroLook look = _held(x, y, 0);
      _turn(look, y * 0.5, -x * 0.5, 0);
      expect(look.pitch, inInclusiveRange(9, 15), reason: 'up is $x, $y');
      expect(look.yaw.abs(), lessThan(0.5));
    }
  });

  test('a leaning mount turns as far as an upright one', () {
    final double part = math.sqrt1_2;
    final GyroLook look = _held(0, part, part);
    _turn(look, 0, -part, -part);
    expect(look.yaw, inInclusiveRange(18, 30));
  });

  test('ignores sensor noise', () {
    final GyroLook look = GyroLook();
    _turn(look, 0.015, -0.015, 0);
    expect(look.yaw, 0);
    expect(look.isSettled, isTrue);
  });

  test('is bounded and springs back to the centre', () {
    final GyroLook look = GyroLook();
    for (int i = 0; i < 20; i++) {
      _turn(look, 3, -3, 0);
      expect(look.yaw, lessThanOrEqualTo(GyroLook.maxYaw + 0.5));
      expect(look.pitch, lessThanOrEqualTo(GyroLook.maxPitch + 0.5));
    }
    for (int i = 0; i < 60 * 60; i++) {
      look.advance(1 / 60);
    }
    expect(look.yaw, closeTo(0, 0.02));
    expect(look.isSettled, isTrue);
  });

  test('does not count the turn of the vehicle twice', () {
    final GyroLook look = GyroLook();
    for (int i = 0; i < 120; i++) {
      look
        ..addRotation(0, -math.pi / 6, 0, 1 / 60)
        ..advance(1 / 60, vehicleTurn: 0.5);
    }
    expect(look.yaw.abs(), lessThan(3));
  });
}
