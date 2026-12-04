import 'package:flutter/foundation.dart';

/// Which sidewalk of a city block a stop is on.
enum BlockSide { north, east, south, west }

enum StopKind { pickup, dropoff }

/// A street address: the middle of one sidewalk of block ([blockX],
/// [blockY]). Resolved to world coordinates by the game's city layout, so
/// mission data stays independent of tile size and rendering.
@immutable
class Address {
  const Address(this.blockX, this.blockY, this.side);

  final int blockX;
  final int blockY;
  final BlockSide side;

  @override
  bool operator ==(Object other) =>
      other is Address &&
      other.blockX == blockX &&
      other.blockY == blockY &&
      other.side == side;

  @override
  int get hashCode => Object.hash(blockX, blockY, side);
}

@immutable
class MissionStop {
  const MissionStop(this.kind, this.label, this.address);

  final StopKind kind;
  final String label;
  final Address address;
}

/// One story mission. All values are tuned against the generated city
/// (seed 2077); `test/mission_catalog_test.dart` checks every mission can
/// be finished in time along real streets.
@immutable
class Mission {
  const Mission({
    required this.id,
    required this.index,
    required this.title,
    required this.client,
    required this.briefing,
    required this.stops,
    required this.timeLimit,
    required this.trafficDensity,
    required this.obstacleCount,
    required this.coinTrails,
    required this.damagePerCrash,
    required this.reward,
    required this.seed,
  });

  final String id;

  /// Zero-based story order (also the unlock order).
  final int index;
  final String title;
  final String client;
  final String briefing;
  final List<MissionStop> stops;

  /// Seconds available for the whole route.
  final double timeLimit;

  /// 0..1 fraction of the maximum number of cars.
  final double trafficDensity;
  final int obstacleCount;

  /// Number of short coin lines scattered around the city.
  final int coinTrails;

  /// Package integrity lost per crash (out of 100).
  final int damagePerCrash;

  /// Coins paid on successful completion.
  final int reward;

  /// Seed for deterministic placement of coins, obstacles and traffic.
  final int seed;

  String get shardId => 'shard_$id';
}

/// The story campaign: Vesper City's last human couriers versus Helix
/// Logistics' drone fleet.
abstract final class MissionCatalog {
  static const List<Mission> all = <Mission>[
    Mission(
      id: 'm01_first_shift',
      index: 0,
      title: 'First Shift',
      client: "Mama Lin's Noodles",
      briefing:
          'Welcome to the Last Mile Collective, rider. Helix drones took the '
          'easy routes; we take the rest. Get this broth across town while '
          "it's still hot.",
      stops: <MissionStop>[
        MissionStop(
          StopKind.dropoff,
          'Ozu Apartments',
          Address(3, 1, BlockSide.east),
        ),
      ],
      timeLimit: 45,
      trafficDensity: 0.25,
      obstacleCount: 6,
      coinTrails: 6,
      damagePerCrash: 20,
      reward: 60,
      seed: 101,
    ),
    Mission(
      id: 'm02_rain_check',
      index: 1,
      title: 'Rain Check',
      client: 'Kestrel Pharmacy',
      briefing:
          'Two prescriptions, two addresses. The drones grounded themselves '
          'for the storm. Funny how the rain never grounds us.',
      stops: <MissionStop>[
        MissionStop(
          StopKind.dropoff,
          'Hollow Tower',
          Address(1, 1, BlockSide.west),
        ),
        MissionStop(
          StopKind.dropoff,
          'Docks Clinic',
          Address(0, 3, BlockSide.south),
        ),
      ],
      timeLimit: 70,
      trafficDensity: 0.4,
      obstacleCount: 10,
      coinTrails: 8,
      damagePerCrash: 20,
      reward: 90,
      seed: 202,
    ),
    Mission(
      id: 'm03_hot_circuit',
      index: 2,
      title: 'Hot Circuit',
      client: 'Volt Alley Repairs',
      briefing:
          'A salvaged neural chip, very fragile. Every bump costs us. '
          'Ride smooth, ride smart.',
      stops: <MissionStop>[
        MissionStop(
          StopKind.pickup,
          'Volt Alley',
          Address(3, 3, BlockSide.north),
        ),
        MissionStop(
          StopKind.dropoff,
          'Spire Lab 9',
          Address(4, 4, BlockSide.west),
        ),
      ],
      timeLimit: 70,
      trafficDensity: 0.5,
      obstacleCount: 12,
      coinTrails: 8,
      damagePerCrash: 34,
      reward: 120,
      seed: 303,
    ),
    Mission(
      id: 'm04_night_market',
      index: 3,
      title: 'Night Market Run',
      client: 'Auntie Sato',
      briefing:
          'Three stalls, three orders, one hungry market. Helix tried to '
          'undercut us here. The market remembers who showed up.',
      stops: <MissionStop>[
        MissionStop(
          StopKind.dropoff,
          'Lantern Stall',
          Address(1, 3, BlockSide.east),
        ),
        MissionStop(
          StopKind.dropoff,
          'Rust Dock Bar',
          Address(0, 4, BlockSide.north),
        ),
        MissionStop(
          StopKind.dropoff,
          'Koi Garden',
          Address(2, 4, BlockSide.south),
        ),
      ],
      timeLimit: 95,
      trafficDensity: 0.55,
      obstacleCount: 14,
      coinTrails: 10,
      damagePerCrash: 20,
      reward: 150,
      seed: 404,
    ),
    Mission(
      id: 'm05_rooftop_rumors',
      index: 4,
      title: 'Rooftop Rumors',
      client: 'Anonymous',
      briefing:
          'No name, double pay. Pick up a sealed case in Chrome Heights and '
          "bring it east. Don't open it. Don't ask.",
      stops: <MissionStop>[
        MissionStop(
          StopKind.pickup,
          'Chrome Heights Lobby',
          Address(0, 0, BlockSide.south),
        ),
        MissionStop(
          StopKind.dropoff,
          'Lantern Row Safehouse',
          Address(4, 0, BlockSide.west),
        ),
      ],
      timeLimit: 65,
      trafficDensity: 0.65,
      obstacleCount: 14,
      coinTrails: 10,
      damagePerCrash: 25,
      reward: 180,
      seed: 505,
    ),
    Mission(
      id: 'm06_helix_blockade',
      index: 5,
      title: 'Helix Blockade',
      client: 'Last Mile Collective',
      briefing:
          'Helix flooded the streets with autocabs to box us out. Supplies '
          'for the Collective garages. Three drops, heavy traffic.',
      stops: <MissionStop>[
        MissionStop(
          StopKind.dropoff,
          'Garage North',
          Address(2, 0, BlockSide.east),
        ),
        MissionStop(
          StopKind.dropoff,
          'Garage West',
          Address(0, 2, BlockSide.north),
        ),
        MissionStop(
          StopKind.dropoff,
          'Garage South',
          Address(2, 4, BlockSide.west),
        ),
      ],
      timeLimit: 100,
      trafficDensity: 0.9,
      obstacleCount: 16,
      coinTrails: 10,
      damagePerCrash: 25,
      reward: 220,
      seed: 606,
    ),
    Mission(
      id: 'm07_ghost_signal',
      index: 6,
      title: 'Ghost Signal',
      client: 'Rhea Okafor, journalist',
      briefing:
          "The case held a Helix drive. Rhea needs the decryption key from "
          'an old relay, then the drive itself. Fragile and hot.',
      stops: <MissionStop>[
        MissionStop(
          StopKind.pickup,
          'Old Relay Station',
          Address(4, 2, BlockSide.south),
        ),
        MissionStop(
          StopKind.pickup,
          'Safehouse Locker',
          Address(4, 0, BlockSide.west),
        ),
        MissionStop(
          StopKind.dropoff,
          "Rhea's Studio",
          Address(1, 4, BlockSide.north),
        ),
      ],
      timeLimit: 95,
      trafficDensity: 0.8,
      obstacleCount: 18,
      coinTrails: 10,
      damagePerCrash: 34,
      reward: 260,
      seed: 707,
    ),
    Mission(
      id: 'm08_the_last_delivery',
      index: 7,
      title: 'The Last Delivery',
      client: 'Everyone',
      briefing:
          'Copies of the story for every newsroom in the city before Helix '
          'can bury it. Four stops, full traffic, no second chances. '
          'Make it count.',
      stops: <MissionStop>[
        MissionStop(
          StopKind.dropoff,
          'Vesper Daily',
          Address(3, 2, BlockSide.east),
        ),
        MissionStop(
          StopKind.dropoff,
          'Spire Broadcast',
          Address(4, 4, BlockSide.north),
        ),
        MissionStop(
          StopKind.dropoff,
          'Docks Pirate Radio',
          Address(0, 4, BlockSide.east),
        ),
        MissionStop(
          StopKind.dropoff,
          'Heights Herald',
          Address(0, 0, BlockSide.east),
        ),
      ],
      timeLimit: 140,
      trafficDensity: 1.0,
      obstacleCount: 20,
      coinTrails: 12,
      damagePerCrash: 25,
      reward: 400,
      seed: 808,
    ),
  ];

  static Mission? byId(String? id) {
    if (id == null) return null;
    for (final Mission m in all) {
      if (m.id == id) return m;
    }
    return null;
  }
}
