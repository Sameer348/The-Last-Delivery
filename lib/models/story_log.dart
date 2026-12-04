import 'package:flutter/foundation.dart';

import 'mission.dart';

/// A story fragment decrypted from one mission's hidden data shard.
@immutable
class StoryLog {
  const StoryLog({
    required this.missionId,
    required this.title,
    required this.source,
    required this.text,
  });

  final String missionId;
  final String title;

  /// Who wrote it (in-world).
  final String source;
  final String text;

  String get shardId => 'shard_$missionId';
}

/// The side story told by the eight data shards, in mission order.
abstract final class StoryArchive {
  static const List<StoryLog> logs = <StoryLog>[
    StoryLog(
      missionId: 'm01_first_shift',
      title: 'Route Optimisation 7.2',
      source: 'Helix Logistics · internal memo',
      text:
          'Human courier share in Vesper City is down to 4%. Projection: '
          'zero within two quarters. Recommend ending contracts with the '
          '"Last Mile Collective" and letting the weather do the rest.',
    ),
    StoryLog(
      missionId: 'm02_rain_check',
      title: 'Grounded',
      source: 'Rider voice note · Kestrel run',
      text:
          'Third storm this week and every drone is sitting on a roof. '
          'Funny thing: the pharmacy says Helix told them the storms were '
          '"unforecastable". Our dispatch saw them coming three days out.',
    ),
    StoryLog(
      missionId: 'm03_hot_circuit',
      title: 'Weather Clause',
      source: 'Helix Logistics · contract draft',
      text:
          'Section 14(b): during declared weather events, Helix is released '
          'from delivery guarantees. Note from legal: "declared" by whom? '
          'Reply: by us. Approved.',
    ),
    StoryLog(
      missionId: 'm04_night_market',
      title: 'Auntie Sato Remembers',
      source: 'Collective oral history',
      text:
          'Before Helix, the market ran on bikes and favours. When the '
          'drones came, the stalls that could not pay for landing pads just '
          'stopped getting stock. Nobody voted on that either.',
    ),
    StoryLog(
      missionId: 'm05_rooftop_rumors',
      title: 'Sealed Case',
      source: 'Unknown sender · encrypted',
      text:
          'If you are reading this, a courier carried it and did not open '
          'it. Good. Inside is proof that Helix seeds the storms to ground '
          'its competition. Find Rhea Okafor. Trust no autocab.',
    ),
    StoryLog(
      missionId: 'm06_helix_blockade',
      title: 'Project Ghost Line',
      source: 'Helix R&D · schematics fragment 1/2',
      text:
          'Prototype human-powered courier frame, built to prove riders were '
          'obsolete. Test riders beat drones in 9 of 10 storm runs. Project '
          'cancelled. Results classified. Frames scrapped... mostly.',
    ),
    StoryLog(
      missionId: 'm07_ghost_signal',
      title: 'Relay 9',
      source: 'Rhea Okafor · field notes',
      text:
          'The relay key works. The drive holds weather-control logs, '
          'signed by Helix leadership. Also something else: the Ghost Line '
          'schematics, fragment 2. Someone wanted riders to have this.',
    ),
    StoryLog(
      missionId: 'm08_the_last_delivery',
      title: 'Morning Edition',
      source: 'Last Mile Collective · broadcast',
      text:
          'To every rider who carried a piece of this: the schematics are '
          'complete. Bay 07 has built one Ghost Line frame, and it is '
          "yours. The city's last mile was never the drones'. It was ours.",
    ),
  ];

  static StoryLog? forMission(String missionId) {
    for (final StoryLog l in logs) {
      if (l.missionId == missionId) return l;
    }
    return null;
  }

  /// Mission number (1-based) where a log's shard is hidden.
  static int missionNumber(StoryLog log) =>
      (MissionCatalog.byId(log.missionId)?.index ?? 0) + 1;
}
