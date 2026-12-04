import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../widgets/game_card.dart';
import '../widgets/neon_button.dart';
import '../widgets/neon_text.dart';

/// Pause menu shown as an overlay above the frozen game.
class PauseOverlay extends StatelessWidget {
  const PauseOverlay({
    super.key,
    required this.onResume,
    required this.onRestart,
    required this.onQuit,
  });

  final VoidCallback onResume;
  final VoidCallback onRestart;
  final VoidCallback onQuit;

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: BackdropFilter(
        filter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
        child: ColoredBox(
          color: AppColors.night.withValues(alpha: 0.55),
          child: SafeArea(
            child: Center(
              child: Padding(
                padding: const EdgeInsets.all(28),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 400),
                  child: GameCard(
                    title: 'Ride paused',
                    glow: 0.7,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        const FlickerText('PAUSED', style: AppText.hero),
                        const SizedBox(height: 24),
                        NeonButton(
                          label: 'Resume',
                          icon: Icons.play_arrow_rounded,
                          style: NeonButtonStyle.primary,
                          onPressed: onResume,
                        ),
                        const SizedBox(height: 12),
                        NeonButton(
                          label: 'Restart ride',
                          icon: Icons.replay_rounded,
                          accent: AppColors.purple,
                          onPressed: onRestart,
                        ),
                        const SizedBox(height: 12),
                        NeonButton(
                          label: 'Quit ride',
                          icon: Icons.logout_rounded,
                          style: NeonButtonStyle.ghost,
                          accent: AppColors.magenta,
                          onPressed: onQuit,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
