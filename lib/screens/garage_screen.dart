import 'package:flutter/material.dart';

import '../app/app_services.dart';
import '../app/theme.dart';
import '../models/bike.dart';
import '../models/player_progress.dart';
import '../services/audio_service.dart';
import '../services/haptics.dart';
import '../services/storage_service.dart';
import '../widgets/bike_preview.dart';
import '../widgets/game_card.dart';
import '../widgets/neon_button.dart';
import '../widgets/neon_dialog.dart';
import '../widgets/screen_scaffold.dart';

/// Bike garage: buy bikes with delivery coins (once campaign stars or data
/// shards unlock them) and choose which one to ride.
class GarageScreen extends StatelessWidget {
  const GarageScreen({super.key});

  Future<void> _buy(BuildContext context, BikeStats bike) async {
    final AppServices services = AppServices.of(context);
    if (!bike.isFree) {
      final bool ok = await showNeonConfirm(
        context,
        title: 'Buy ${bike.name}?',
        message:
            '${bike.price} coins from your wallet. The bike is equipped '
            'straight away.',
        confirmLabel: 'Buy · ${bike.price}',
        accent: bike.frameColor,
      );
      if (!ok) return;
    }
    final PurchaseResult r = await services.storage.purchaseBike(bike);
    if (r == PurchaseResult.purchased) {
      services.audio.play(Sfx.pickup);
      Haptics.medium();
    }
  }

  @override
  Widget build(BuildContext context) {
    final StorageService storage = AppServices.of(context).storage;
    return ScreenScaffold(
      title: 'Garage',
      subtitle: 'Bay 07',
      accent: AppColors.purple,
      body: ValueListenableBuilder<PlayerProgress>(
        valueListenable: storage.progress,
        builder: (BuildContext context, PlayerProgress p, _) {
          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
            children: <Widget>[
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: <Widget>[
                  StatChip(icon: Icons.toll_rounded, value: '${p.coins}'),
                  StatChip(
                    icon: Icons.star_rounded,
                    value: '${p.totalStars}',
                    accent: AppColors.cyan,
                  ),
                  StatChip(
                    icon: Icons.diamond_outlined,
                    value: '${p.collectedShards.length}',
                    accent: AppColors.magenta,
                  ),
                ],
              ),
              const SizedBox(height: 18),
              for (final BikeStats bike in BikeStats.all) ...<Widget>[
                _BikeCard(
                  bike: bike,
                  progress: p,
                  onBuy: () => _buy(context, bike),
                  onSelect: () {
                    Haptics.selection();
                    storage.selectBike(bike.id);
                  },
                ),
                const SizedBox(height: 14),
              ],
            ],
          );
        },
      ),
    );
  }
}

enum _BikeState { equipped, owned, buyable, tooExpensive, locked }

class _BikeCard extends StatelessWidget {
  const _BikeCard({
    required this.bike,
    required this.progress,
    required this.onBuy,
    required this.onSelect,
  });

  final BikeStats bike;
  final PlayerProgress progress;
  final VoidCallback onBuy;
  final VoidCallback onSelect;

  _BikeState get _state {
    if (progress.selectedBikeId == bike.id) return _BikeState.equipped;
    if (progress.ownedBikeIds.contains(bike.id)) return _BikeState.owned;
    if (!bike.meetsRequirements(
      stars: progress.totalStars,
      shards: progress.collectedShards.length,
    )) {
      return _BikeState.locked;
    }
    return progress.coins >= bike.price
        ? _BikeState.buyable
        : _BikeState.tooExpensive;
  }

  String get _requirement {
    final List<String> parts = <String>[
      if (bike.requiredStars > 0)
        '${bike.requiredStars} stars (${progress.totalStars})',
      if (bike.requiredShards > 0)
        '${bike.requiredShards} data shards '
            '(${progress.collectedShards.length})',
    ];
    return 'Unlocks with ${parts.join(' + ')}';
  }

  @override
  Widget build(BuildContext context) {
    final _BikeState state = _state;
    final bool locked = state == _BikeState.locked;
    final Color accent = locked ? AppColors.textFaint : bike.frameColor;

    final String status = switch (state) {
      _BikeState.equipped => 'Equipped',
      _BikeState.owned => 'In your bay',
      _BikeState.locked => 'Locked',
      _ when bike.isFree => 'Reward',
      _ => '${bike.price} coins',
    };

    final Widget action = switch (state) {
      _BikeState.equipped => const NeonButton(
        label: 'Riding',
        icon: Icons.check_rounded,
        style: NeonButtonStyle.ghost,
        height: 50,
        onPressed: null,
      ),
      _BikeState.owned => NeonButton(
        label: 'Ride this bike',
        icon: Icons.pedal_bike_rounded,
        accent: accent,
        height: 50,
        onPressed: onSelect,
      ),
      _BikeState.buyable => NeonButton(
        label: bike.isFree ? 'Claim' : 'Buy',
        caption: bike.isFree ? 'FREE' : '${bike.price}',
        icon: Icons.toll_rounded,
        style: NeonButtonStyle.primary,
        accent: accent,
        height: 52,
        onPressed: onBuy,
      ),
      _BikeState.tooExpensive => NeonButton(
        label: 'Need ${bike.price - progress.coins} more',
        icon: Icons.toll_rounded,
        style: NeonButtonStyle.ghost,
        height: 50,
        onPressed: null,
      ),
      _BikeState.locked => const NeonButton(
        label: 'Locked',
        icon: Icons.lock_outline_rounded,
        style: NeonButtonStyle.ghost,
        height: 50,
        onPressed: null,
      ),
    };

    return Semantics(
      container: true,
      label: '${bike.name}, $status',
      child: GameCard(
        title: status,
        accent: accent,
        glow: state == _BikeState.equipped ? 0.7 : 0.3,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            SizedBox(
              height: 110,
              child: BikePreview(bike: bike, locked: locked),
            ),
            const SizedBox(height: 10),
            Text(
              bike.name.toUpperCase(),
              style: AppText.button.copyWith(
                color: locked ? AppColors.textMuted : AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              locked ? _requirement : bike.tagline,
              style: AppText.body.copyWith(
                color: AppColors.textMuted,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 14),
            _StatBar('Top speed', bike.speedRating, accent),
            _StatBar('Acceleration', bike.accelRating, accent),
            _StatBar('Handling', bike.handlingRating, accent),
            _StatBar('Cargo armour', bike.toughnessRating, accent),
            const SizedBox(height: 14),
            action,
          ],
        ),
      ),
    );
  }
}

/// Segmented neon meter (10 cells).
class _StatBar extends StatelessWidget {
  const _StatBar(this.label, this.value, this.accent);

  final String label;
  final double value;
  final Color accent;

  static const int _cells = 10;

  @override
  Widget build(BuildContext context) {
    final int filled = (value * _cells).round().clamp(1, _cells);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: <Widget>[
          SizedBox(
            width: 116,
            child: Text(
              label.toUpperCase(),
              style: AppText.label.copyWith(
                fontSize: 10,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Row(
              children: <Widget>[
                for (int i = 0; i < _cells; i++)
                  Expanded(
                    child: Container(
                      height: 8,
                      margin: const EdgeInsets.only(right: 3),
                      decoration: BoxDecoration(
                        color: i < filled
                            ? accent.withValues(alpha: 0.35 + 0.065 * i)
                            : AppColors.navyLight,
                        boxShadow: i < filled && i == filled - 1
                            ? <BoxShadow>[
                                BoxShadow(
                                  color: accent.withValues(alpha: 0.6),
                                  blurRadius: 6,
                                ),
                              ]
                            : null,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
