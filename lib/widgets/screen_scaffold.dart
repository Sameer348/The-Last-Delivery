import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'neon_button.dart';
import 'neon_city_background.dart';
import 'neon_text.dart';

/// Standard layout for secondary screens: animated city backdrop, safe-area
/// aware header with back button and title, and a width-constrained body so
/// content stays readable on iPad / large iPhones.
class ScreenScaffold extends StatelessWidget {
  const ScreenScaffold({
    super.key,
    required this.title,
    required this.body,
    this.subtitle,
    this.trailing,
    this.accent = AppColors.cyan,
    this.rainDensity = 0.6,
  });

  final String title;
  final String? subtitle;
  final Widget body;
  final Widget? trailing;
  final Color accent;
  final double rainDensity;

  static const double maxContentWidth = 520;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.night,
      body: NeonCityBackground(
        rainDensity: rainDensity,
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: maxContentWidth),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                    child: Row(
                      children: <Widget>[
                        NeonIconButton(
                          icon: Icons.arrow_back_ios_new_rounded,
                          semanticLabel: 'Back',
                          accent: accent,
                          onPressed: () => Navigator.of(context).maybePop(),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              if (subtitle != null)
                                NeonLabel(subtitle!, color: accent),
                              const SizedBox(height: 4),
                              FlickerText(
                                title.toUpperCase(),
                                style: AppText.title,
                                color: accent,
                                flicker: false,
                                textAlign: TextAlign.start,
                              ),
                            ],
                          ),
                        ),
                        ?trailing,
                      ],
                    ),
                  ),
                  Expanded(child: body),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
