import 'dart:async';

import 'package:flutter/material.dart';

import '../app/routes.dart';
import '../app/theme.dart';
import '../widgets/logo_mark.dart';
import '../widgets/neon_city_background.dart';
import '../widgets/neon_text.dart';

/// Animated intro: the emblem draws itself, the title powers on, a boot bar
/// fills, then we cross-fade to the main menu. Tap anywhere to skip.
class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen>
    with SingleTickerProviderStateMixin {
  static const Duration _duration = Duration(milliseconds: 2600);

  late final AnimationController _intro = AnimationController(
    vsync: this,
    duration: _duration,
  );
  bool _leaving = false;

  @override
  void initState() {
    super.initState();
    _intro.addStatusListener((AnimationStatus status) {
      if (status == AnimationStatus.completed) {
        // Brief hold on the finished logo before leaving.
        Timer(const Duration(milliseconds: 250), _goHome);
      }
    });
    _intro.forward();
  }

  void _goHome() {
    if (!mounted || _leaving) return;
    _leaving = true;
    Navigator.of(context).pushReplacementNamed(AppRoutes.home);
  }

  @override
  void dispose() {
    _intro.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.night,
      body: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _goHome,
        child: NeonCityBackground(
          rainDensity: 0.8,
          child: SafeArea(
            child: AnimatedBuilder(
              animation: _intro,
              builder: (BuildContext context, _) {
                final double t = _intro.value;
                final double titleT = Curves.easeOut.transform(
                  ((t - 0.35) / 0.3).clamp(0, 1),
                );
                final double barT = ((t - 0.2) / 0.8).clamp(0.0, 1.0);
                return Column(
                  children: <Widget>[
                    const Spacer(flex: 3),
                    LogoMark(size: 132, progress: (t / 0.7).clamp(0, 1)),
                    const SizedBox(height: 28),
                    Opacity(
                      opacity: titleT,
                      child: Transform.translate(
                        offset: Offset(0, 12 * (1 - titleT)),
                        child: Column(
                          children: <Widget>[
                            Text(
                              'THE LAST',
                              style: AppText.label.copyWith(
                                fontSize: 14,
                                letterSpacing: 10,
                                color: AppColors.purple,
                              ),
                            ),
                            const SizedBox(height: 6),
                            FlickerText(
                              'DELIVERY',
                              style: AppText.hero.copyWith(fontSize: 40),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(flex: 3),
                    _BootBar(progress: barT),
                    const SizedBox(height: 40),
                  ],
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _BootBar extends StatelessWidget {
  const _BootBar({required this.progress});

  final double progress;

  static const List<String> _steps = <String>[
    'BOOTING NAV-LINK',
    'CALIBRATING GYRO',
    'SYNCING ROUTES',
    'READY TO RIDE',
  ];

  @override
  Widget build(BuildContext context) {
    final int step = (progress * _steps.length).floor().clamp(
      0,
      _steps.length - 1,
    );
    return SizedBox(
      width: 220,
      child: Column(
        children: <Widget>[
          Text(_steps[step], style: AppText.label),
          const SizedBox(height: 10),
          Container(
            height: 3,
            color: AppColors.navyLight,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: progress,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: <Color>[AppColors.purple, AppColors.cyan],
                  ),
                  boxShadow: <BoxShadow>[
                    BoxShadow(
                      color: AppColors.cyan.withValues(alpha: 0.7),
                      blurRadius: 8,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
