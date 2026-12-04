import 'package:flutter/material.dart';

import '../app/app_services.dart';
import '../app/theme.dart';
import '../models/game_settings.dart';
import '../models/player_progress.dart';
import '../services/audio_service.dart';
import '../services/storage_service.dart';
import '../widgets/game_card.dart';
import '../widgets/neon_button.dart';
import '../widgets/neon_controls.dart';
import '../widgets/neon_dialog.dart';
import '../widgets/screen_scaffold.dart';

/// Audio, feel and control preferences, the local-save summary and the
/// privacy statement. Every change applies immediately; volumes are
/// written to disk when the slider is released.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _erase(BuildContext context, StorageService storage) async {
    final bool ok = await showNeonConfirm(
      context,
      title: 'Erase progress?',
      message:
          'Coins, stars, bikes and data shards on this device are deleted. '
          'Your settings are kept. This cannot be undone.',
      confirmLabel: 'Erase',
      accent: AppColors.danger,
    );
    if (ok) await storage.eraseProgress();
  }

  @override
  Widget build(BuildContext context) {
    final AppServices services = AppServices.of(context);
    final StorageService storage = services.storage;
    final AudioService audio = services.audio;

    return ScreenScaffold(
      title: 'Settings',
      subtitle: 'System',
      body: ValueListenableBuilder<GameSettings>(
        valueListenable: storage.settings,
        builder: (BuildContext context, GameSettings s, _) {
          // Live preview while dragging; persisted on release.
          void preview(GameSettings v) => storage.settings.value = v;
          void save(GameSettings v) => storage.saveSettings(v);

          return ListView(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
            children: <Widget>[
              GameCard(
                title: 'Audio',
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    NeonSlider(
                      label: 'Music & rain',
                      icon: Icons.music_note_rounded,
                      value: s.musicVolume,
                      onChanged: (double v) =>
                          preview(s.copyWith(musicVolume: v)),
                      onChangeEnd: (double v) =>
                          save(s.copyWith(musicVolume: v)),
                    ),
                    const SizedBox(height: 18),
                    NeonSlider(
                      label: 'Sound effects',
                      icon: Icons.graphic_eq_rounded,
                      accent: AppColors.amber,
                      value: s.sfxVolume,
                      onChanged: (double v) =>
                          preview(s.copyWith(sfxVolume: v)),
                      onChangeEnd: (double v) {
                        save(s.copyWith(sfxVolume: v));
                        audio.play(Sfx.coin); // Hear the new level.
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GameCard(
                title: 'Feel',
                accent: AppColors.purple,
                child: Column(
                  children: <Widget>[
                    NeonSwitch(
                      label: 'Haptics',
                      description: 'Vibration on crashes, pickups and taps',
                      icon: Icons.vibration_rounded,
                      accent: AppColors.purple,
                      value: s.haptics,
                      onChanged: (bool v) => save(s.copyWith(haptics: v)),
                    ),
                    const SizedBox(height: 8),
                    NeonSwitch(
                      label: 'Reduce motion',
                      description:
                          'No screen shake or colour flashes, dimmer lightning',
                      icon: Icons.motion_photos_off_outlined,
                      accent: AppColors.purple,
                      value: s.reduceMotion,
                      onChanged: (bool v) => save(s.copyWith(reduceMotion: v)),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              GameCard(
                title: 'Controls',
                accent: AppColors.magenta,
                child: NeonSegmented<JoystickSize>(
                  label: 'Joystick size',
                  accent: AppColors.magenta,
                  options: JoystickSize.values,
                  selected: s.joystickSize,
                  labelOf: (JoystickSize j) => j.name,
                  onSelected: (JoystickSize j) =>
                      save(s.copyWith(joystickSize: j)),
                ),
              ),
              const SizedBox(height: 14),
              _SaveCard(
                storage: storage,
                onErase: () => _erase(context, storage),
              ),
              const SizedBox(height: 14),
              GameCard(
                title: 'Privacy',
                accent: AppColors.purple,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    const _PrivacyLine('No ads, analytics or tracking'),
                    const _PrivacyLine('No accounts, no network access'),
                    _PrivacyLine(
                      storage.isPersistent
                          ? 'Progress saved only on this device'
                          : 'Local storage unavailable: progress kept in memory',
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Local save summary and the erase button.
class _SaveCard extends StatelessWidget {
  const _SaveCard({required this.storage, required this.onErase});

  final StorageService storage;
  final VoidCallback onErase;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlayerProgress>(
      valueListenable: storage.progress,
      builder: (BuildContext context, PlayerProgress p, _) {
        return GameCard(
          title: 'Save data',
          accent: AppColors.danger,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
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
                    icon: Icons.local_shipping_outlined,
                    value: '${p.totalDeliveries}',
                    accent: AppColors.purple,
                  ),
                  StatChip(
                    icon: Icons.pedal_bike_rounded,
                    value: '${p.ownedBikeIds.length}',
                    accent: AppColors.magenta,
                  ),
                ],
              ),
              const SizedBox(height: 16),
              NeonButton(
                label: 'Erase progress',
                icon: Icons.delete_outline_rounded,
                style: NeonButtonStyle.ghost,
                accent: AppColors.danger,
                height: 50,
                onPressed: p.hasStarted ? onErase : null,
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PrivacyLine extends StatelessWidget {
  const _PrivacyLine(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.shield_moon_outlined,
            size: 18,
            color: AppColors.purple,
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(text, style: AppText.body)),
        ],
      ),
    );
  }
}
