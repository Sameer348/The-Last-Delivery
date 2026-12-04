import 'package:flutter/material.dart';

import '../app/theme.dart';
import '../widgets/game_card.dart';
import '../widgets/logo_mark.dart';
import '../widgets/screen_scaffold.dart';

class CreditsScreen extends StatelessWidget {
  const CreditsScreen({super.key});

  static const List<(String, String)> _credits = <(String, String)>[
    ('Game design & code', 'The Last Delivery team'),
    ('Engine', 'Flutter · Flame'),
    ('Art direction', 'Procedural neon, drawn in code'),
    ('Typography', 'Avenir Next · Menlo (iOS system fonts)'),
  ];

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: 'Credits',
      subtitle: 'Crew manifest',
      accent: AppColors.purple,
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 24, 20, 32),
        children: <Widget>[
          const Center(child: LogoMark(size: 96)),
          const SizedBox(height: 24),
          GameCard(
            title: 'Crew',
            accent: AppColors.purple,
            child: Column(
              children: <Widget>[
                for (final (String role, String name) in _credits)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(role.toUpperCase(), style: AppText.label),
                        const SizedBox(height: 4),
                        Text(name, style: AppText.body),
                      ],
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          GameCard(
            title: 'Open source',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text(
                  'Built with open-source software. Tap below to view the '
                  'licenses of every bundled package.',
                  style: AppText.body.copyWith(color: AppColors.textMuted),
                ),
                const SizedBox(height: 14),
                GestureDetector(
                  onTap: () => showLicensePage(
                    context: context,
                    applicationName: 'The Last Delivery',
                    applicationVersion: '1.0.0',
                  ),
                  child: Text(
                    'VIEW LICENSES  ›',
                    style: AppText.label.copyWith(color: AppColors.cyan),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 28),
          Text(
            'Thanks for riding.',
            textAlign: TextAlign.center,
            style: AppText.body.copyWith(color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}
