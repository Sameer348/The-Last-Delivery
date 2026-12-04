import 'dart:ui';

/// Colours used by the game renderer. Kept separate from the Flutter UI
/// theme so the engine layer has no dependency on app/screens code.
abstract final class GamePalette {
  static const Color background = Color(0xFF050916);
  static const Color asphalt = Color(0xFF121833);
  static const Color asphaltWet = Color(0xFF1A2245);
  static const Color laneMark = Color(0xFFFFC34D);
  static const Color crosswalk = Color(0xFFB9C6E8);
  static const Color sidewalk = Color(0xFF222A4C);
  static const Color sidewalkSeam = Color(0xFF2C3660);
  static const Color alley = Color(0xFF0C1024);
  static const Color park = Color(0xFF0D2629);
  static const Color parkTree = Color(0xFF0F3A36);
  static const Color plaza = Color(0xFF1B2147);
  static const Color plazaTile = Color(0xFF232A55);
  static const Color shadow = Color(0x99000000);

  static const Color cyan = Color(0xFF22F2FF);
  static const Color purple = Color(0xFFB04DFF);
  static const Color magenta = Color(0xFFFF3DB8);
  static const Color amber = Color(0xFFFFC34D);
  static const Color teal = Color(0xFF2BFFB5);
  static const Color red = Color(0xFFFF4D6D);

  static const List<Color> neon = <Color>[cyan, purple, magenta, amber, teal];
}
