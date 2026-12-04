import 'dart:ui';

import 'package:flutter/foundation.dart';

/// A bike in the garage: handling (world px, seconds, radians), how hard
/// crashes hit the package, and what it takes to get one.
@immutable
class BikeStats {
  const BikeStats({
    required this.id,
    required this.name,
    required this.tagline,
    required this.maxSpeed,
    required this.acceleration,
    required this.braking,
    required this.coastDrag,
    required this.turnRate,
    required this.damageTaken,
    required this.frameColor,
    this.price = 0,
    this.requiredStars = 0,
    this.requiredShards = 0,
  });

  final String id;
  final String name;
  final String tagline;
  final double maxSpeed;
  final double acceleration;
  final double braking;
  final double coastDrag;
  final double turnRate;

  /// Multiplier on package damage per crash (lower = tougher cargo box).
  final double damageTaken;
  final Color frameColor;

  /// Coins needed to buy it (0 = free once unlocked).
  final int price;

  /// Campaign stars needed before it can be bought.
  final int requiredStars;

  /// Data shards needed before it can be bought.
  final int requiredShards;

  bool get isFree => price == 0;

  /// True if the player's campaign record unlocks this bike.
  bool meetsRequirements({required int stars, required int shards}) =>
      stars >= requiredStars && shards >= requiredShards;

  // ---- 0..1 ratings for the garage bars ----------------------------------
  double get speedRating => _norm(maxSpeed, 200, 320);
  double get accelRating => _norm(acceleration, 220, 460);
  double get handlingRating => _norm(turnRate, 3.6, 5.1);
  double get toughnessRating => _norm(1.4 - damageTaken, 0, 1);

  static double _norm(double v, double lo, double hi) =>
      ((v - lo) / (hi - lo)).clamp(0.08, 1.0);

  static const BikeStats streetRunner = BikeStats(
    id: 'street_runner',
    name: 'Street Runner',
    tagline: 'Collective-issue steel. Honest and forgiving.',
    maxSpeed: 250,
    acceleration: 300,
    braking: 620,
    coastDrag: 170,
    turnRate: 4.4,
    damageTaken: 1,
    frameColor: Color(0xFF22F2FF),
  );

  static const BikeStats voltCourier = BikeStats(
    id: 'volt_courier',
    name: 'Volt Courier',
    tagline: 'Hub-motor kick off every light. Light rack, rattly box.',
    maxSpeed: 265,
    acceleration: 420,
    braking: 660,
    coastDrag: 160,
    turnRate: 4.6,
    damageTaken: 1.1,
    frameColor: Color(0xFF2BFFB5),
    price: 300,
  );

  static const BikeStats ironMule = BikeStats(
    id: 'iron_mule',
    name: 'Iron Mule',
    tagline: 'Armoured cargo frame. Slow to turn, shrugs off bumpers.',
    maxSpeed: 235,
    acceleration: 260,
    braking: 700,
    coastDrag: 180,
    turnRate: 3.9,
    damageTaken: 0.5,
    frameColor: Color(0xFFFFC34D),
    price: 450,
    requiredStars: 6,
  );

  static const BikeStats nightHawk = BikeStats(
    id: 'night_hawk',
    name: 'Night Hawk',
    tagline: 'Carbon racer from the old fixie leagues. Fragile, furious.',
    maxSpeed: 305,
    acceleration: 370,
    braking: 600,
    coastDrag: 150,
    turnRate: 4.8,
    damageTaken: 1.25,
    frameColor: Color(0xFFFF3DB8),
    price: 900,
    requiredStars: 12,
  );

  static const BikeStats ghostLine = BikeStats(
    id: 'ghost_line',
    name: 'Ghost Line',
    tagline: "Helix's stolen prototype, rebuilt from the shards' schematics.",
    maxSpeed: 290,
    acceleration: 400,
    braking: 680,
    coastDrag: 160,
    turnRate: 5,
    damageTaken: 0.75,
    frameColor: Color(0xFFB04DFF),
    requiredShards: 8,
  );

  /// Garage order.
  static const List<BikeStats> all = <BikeStats>[
    streetRunner,
    voltCourier,
    ironMule,
    nightHawk,
    ghostLine,
  ];

  static BikeStats byId(String id) =>
      all.firstWhere((BikeStats b) => b.id == id, orElse: () => streetRunner);

  /// Converts world speed to the km/h shown on the HUD.
  static double toKmh(double pxPerSecond) => pxPerSecond * 0.14;
}
