import 'package:flutter/material.dart';

import '../app/theme.dart';
import 'game_card.dart';
import 'neon_button.dart';

/// Shows a custom neon confirmation dialog. Resolves to `true` only when the
/// user taps the confirm button.
Future<bool> showNeonConfirm(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  String cancelLabel = 'Cancel',
  Color accent = AppColors.magenta,
}) async {
  final bool? result = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: title,
    barrierColor: const Color(0xB3020410),
    transitionDuration: const Duration(milliseconds: 260),
    pageBuilder: (BuildContext context, _, _) {
      return SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Material(
                type: MaterialType.transparency,
                child: GameCard(
                  title: title,
                  accent: accent,
                  glow: 0.8,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      Text(message, style: AppText.body),
                      const SizedBox(height: 24),
                      NeonButton(
                        label: confirmLabel,
                        style: NeonButtonStyle.primary,
                        accent: accent,
                        height: 52,
                        onPressed: () => Navigator.of(context).pop(true),
                      ),
                      const SizedBox(height: 12),
                      NeonButton(
                        label: cancelLabel,
                        style: NeonButtonStyle.ghost,
                        height: 48,
                        onPressed: () => Navigator.of(context).pop(false),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder:
        (BuildContext context, Animation<double> animation, _, Widget child) {
          final Animation<double> curved = CurvedAnimation(
            parent: animation,
            curve: Curves.easeOutCubic,
          );
          return FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              scale: Tween<double>(begin: 0.92, end: 1).animate(curved),
              child: child,
            ),
          );
        },
  );
  return result ?? false;
}
