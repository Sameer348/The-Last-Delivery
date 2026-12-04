import 'dart:math' as math;

import 'package:flame/extensions.dart';
import 'package:flutter/services.dart';

/// Input contract between the Flutter UI and the game engine.
///
/// The on-screen joystick (a Flutter widget) writes into this object; the
/// game reads [direction] each frame. Keyboard input (hardware keyboard,
/// iPad Magic Keyboard, or the Mac running the simulator) is merged in so
/// the game is also testable without touch.
class PlayerInput {
  final Vector2 _joystick = Vector2.zero();
  final Vector2 _keyboard = Vector2.zero();
  final Vector2 _out = Vector2.zero();

  /// Sets joystick deflection; components are clamped to the unit circle.
  void setJoystick(double x, double y) {
    _joystick.setValues(x, y);
    if (_joystick.length2 > 1) _joystick.normalize();
  }

  void reset() {
    _joystick.setZero();
    _keyboard.setZero();
  }

  /// Updates the keyboard vector from the set of held keys.
  void setKeys(Set<LogicalKeyboardKey> keys) {
    double x = 0;
    double y = 0;
    if (keys.contains(LogicalKeyboardKey.arrowLeft) ||
        keys.contains(LogicalKeyboardKey.keyA)) {
      x -= 1;
    }
    if (keys.contains(LogicalKeyboardKey.arrowRight) ||
        keys.contains(LogicalKeyboardKey.keyD)) {
      x += 1;
    }
    if (keys.contains(LogicalKeyboardKey.arrowUp) ||
        keys.contains(LogicalKeyboardKey.keyW)) {
      y -= 1;
    }
    if (keys.contains(LogicalKeyboardKey.arrowDown) ||
        keys.contains(LogicalKeyboardKey.keyS)) {
      y += 1;
    }
    _keyboard.setValues(x, y);
    if (_keyboard.length2 > 1) _keyboard.scale(1 / math.sqrt2);
  }

  /// Desired direction + throttle; length is in [0, 1]. Joystick wins when
  /// both are active. The returned vector is reused: do not store it.
  Vector2 get direction {
    if (_joystick.length2 > 0) return _out..setFrom(_joystick);
    return _out..setFrom(_keyboard);
  }
}
