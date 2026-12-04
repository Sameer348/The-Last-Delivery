import 'package:flutter/foundation.dart';

/// Size of the on-screen joystick.
enum JoystickSize {
  small(0.85),
  medium(1),
  large(1.2);

  const JoystickSize(this.scale);
  final double scale;
}

/// Player preferences. Stored on the device only, separately from
/// campaign progress (erasing progress keeps these).
@immutable
class GameSettings {
  const GameSettings({
    this.musicVolume = 0.8,
    this.sfxVolume = 1,
    this.haptics = true,
    this.reduceMotion = false,
    this.joystickSize = JoystickSize.medium,
  });

  /// Music and rain ambience, 0..1.
  final double musicVolume;

  /// Sound effects, 0..1.
  final double sfxVolume;
  final bool haptics;

  /// Turns off screen shake and full-screen colour flashes.
  final bool reduceMotion;
  final JoystickSize joystickSize;

  /// Defensive parse: bad or missing fields fall back to defaults.
  factory GameSettings.fromJson(Map<String, dynamic> json) {
    const GameSettings d = GameSettings();

    double vol(String key, double fallback) {
      final Object? v = json[key];
      return v is num && v.isFinite ? v.toDouble().clamp(0.0, 1.0) : fallback;
    }

    bool flag(String key, bool fallback) {
      final Object? v = json[key];
      return v is bool ? v : fallback;
    }

    final Object? size = json['joystickSize'];
    return GameSettings(
      musicVolume: vol('musicVolume', d.musicVolume),
      sfxVolume: vol('sfxVolume', d.sfxVolume),
      haptics: flag('haptics', d.haptics),
      reduceMotion: flag('reduceMotion', d.reduceMotion),
      joystickSize: JoystickSize.values.firstWhere(
        (JoystickSize s) => s.name == size,
        orElse: () => d.joystickSize,
      ),
    );
  }

  Map<String, dynamic> toJson() => <String, dynamic>{
    'musicVolume': musicVolume,
    'sfxVolume': sfxVolume,
    'haptics': haptics,
    'reduceMotion': reduceMotion,
    'joystickSize': joystickSize.name,
  };

  GameSettings copyWith({
    double? musicVolume,
    double? sfxVolume,
    bool? haptics,
    bool? reduceMotion,
    JoystickSize? joystickSize,
  }) {
    return GameSettings(
      musicVolume: musicVolume ?? this.musicVolume,
      sfxVolume: sfxVolume ?? this.sfxVolume,
      haptics: haptics ?? this.haptics,
      reduceMotion: reduceMotion ?? this.reduceMotion,
      joystickSize: joystickSize ?? this.joystickSize,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is GameSettings &&
      other.musicVolume == musicVolume &&
      other.sfxVolume == sfxVolume &&
      other.haptics == haptics &&
      other.reduceMotion == reduceMotion &&
      other.joystickSize == joystickSize;

  @override
  int get hashCode =>
      Object.hash(musicVolume, sfxVolume, haptics, reduceMotion, joystickSize);
}
