import 'package:flutter/material.dart';

import '../app/app_services.dart';
import '../app/routes.dart';
import '../app/theme.dart';
import '../models/bike.dart';
import '../models/player_progress.dart';
import '../services/storage_service.dart';
import '../widgets/game_card.dart';
import '../widgets/logo_mark.dart';
import '../widgets/neon_button.dart';
import '../widgets/neon_city_background.dart';
import '../widgets/neon_dialog.dart';
import '../widgets/neon_text.dart';

/// Main menu. Buttons enter with a staggered slide/fade; "Continue" only
/// appears when a local save exists.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entrance = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..forward();

  StorageService get _storage => AppServices.of(context).storage;

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  Future<void> _onNewGame() async {
    if (_storage.hasSave) {
      final bool confirmed = await showNeonConfirm(
        context,
        title: 'Overwrite save?',
        message:
            'Starting a new game erases your current route log, coins and '
            'garage. This cannot be undone.',
        confirmLabel: 'Start fresh',
      );
      if (!confirmed || !mounted) return;
    }
    await _storage.startNewGame();
    if (!mounted) return;
    Navigator.of(context).pushNamed(AppRoutes.missions);
  }

  void _open(String route) => Navigator.of(context).pushNamed(route);

  /// Wraps [child] in a staggered entrance animation slot [index].
  Widget _stagger(int index, Widget child) {
    final double start = (0.15 + index * 0.08).clamp(0.0, 0.9);
    final Animation<double> anim = CurvedAnimation(
      parent: _entrance,
      curve: Interval(
        start,
        (start + 0.4).clamp(0.0, 1.0),
        curve: Curves.easeOutCubic,
      ),
    );
    return FadeTransition(
      opacity: anim,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0.12, 0),
          end: Offset.zero,
        ).animate(anim),
        child: child,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.night,
      body: NeonCityBackground(
        child: SafeArea(
          child: LayoutBuilder(
            builder: (BuildContext context, BoxConstraints constraints) {
              // Scale the title with the viewport: small iPhones (SE) get a
              // tighter layout, tablets get a bigger hero.
              final double heroSize = (constraints.maxWidth * 0.13).clamp(
                34.0,
                64.0,
              );
              final bool compact = constraints.maxHeight < 640;
              return Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: constraints.maxHeight,
                      ),
                      child: IntrinsicHeight(
                        child: ValueListenableBuilder<PlayerProgress>(
                          valueListenable: _storage.progress,
                          builder:
                              (
                                BuildContext context,
                                PlayerProgress progress,
                                _,
                              ) {
                                return _buildMenu(progress, heroSize, compact);
                              },
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// "2 READY" when bikes can be bought or claimed right now.
  String? _garageCaption(PlayerProgress p) {
    final int ready = BikeStats.all
        .where(
          (BikeStats b) =>
              !p.ownedBikeIds.contains(b.id) &&
              p.coins >= b.price &&
              b.meetsRequirements(
                stars: p.totalStars,
                shards: p.collectedShards.length,
              ),
        )
        .length;
    return ready > 0 ? '$ready READY' : null;
  }

  Widget _buildMenu(PlayerProgress progress, double heroSize, bool compact) {
    final double gap = compact ? 10 : 14;
    int slot = 0;
    final List<Widget> buttons = <Widget>[
      if (progress.hasStarted)
        NeonButton(
          label: 'Continue',
          icon: Icons.play_arrow_rounded,
          caption: 'MISSION ${progress.highestUnlockedMission + 1}',
          style: NeonButtonStyle.primary,
          onPressed: () => _open(AppRoutes.missions),
        ),
      NeonButton(
        label: 'New Game',
        icon: Icons.bolt_rounded,
        style: progress.hasStarted
            ? NeonButtonStyle.secondary
            : NeonButtonStyle.primary,
        accent: progress.hasStarted ? AppColors.purple : AppColors.cyan,
        onPressed: _onNewGame,
      ),
      NeonButton(
        label: 'Missions',
        icon: Icons.route_rounded,
        onPressed: progress.hasStarted ? () => _open(AppRoutes.missions) : null,
      ),
      NeonButton(
        label: 'Garage',
        icon: Icons.pedal_bike_rounded,
        caption: _garageCaption(progress),
        accent: AppColors.purple,
        onPressed: () => _open(AppRoutes.garage),
      ),
      Row(
        children: <Widget>[
          Expanded(
            child: NeonButton(
              label: 'Settings',
              style: NeonButtonStyle.ghost,
              height: 50,
              onPressed: () => _open(AppRoutes.settings),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: NeonButton(
              label: 'Credits',
              style: NeonButtonStyle.ghost,
              height: 50,
              onPressed: () => _open(AppRoutes.credits),
            ),
          ),
        ],
      ),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        SizedBox(height: compact ? 16 : 36),
        _stagger(slot++, Center(child: LogoMark(size: compact ? 64 : 84))),
        SizedBox(height: compact ? 12 : 20),
        _stagger(
          slot++,
          Column(
            children: <Widget>[
              Text(
                'THE LAST',
                style: AppText.label.copyWith(
                  fontSize: 13,
                  letterSpacing: 10,
                  color: AppColors.purple,
                  shadows: AppGlow.text(AppColors.purple, strength: 0.5),
                ),
              ),
              const SizedBox(height: 4),
              FlickerText(
                'DELIVERY',
                style: AppText.hero.copyWith(fontSize: heroSize),
              ),
              const SizedBox(height: 10),
              Text(
                'Vesper City never sleeps. Neither do you.',
                textAlign: TextAlign.center,
                style: AppText.body.copyWith(
                  color: AppColors.textMuted,
                  fontSize: 14,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        SizedBox(height: compact ? 20 : 32),
        for (final Widget b in buttons) ...<Widget>[
          _stagger(slot++, b),
          SizedBox(height: gap),
        ],
        SizedBox(height: compact ? 8 : 16),
        _stagger(
          slot++,
          // Wraps onto a second line on narrow phones with big wallets
          // instead of overflowing.
          Wrap(
            spacing: 10,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            alignment: WrapAlignment.spaceBetween,
            children: <Widget>[
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: <Widget>[
                  StatChip(
                    icon: Icons.toll_rounded,
                    value: '${progress.coins}',
                  ),
                  StatChip(
                    icon: Icons.inventory_2_outlined,
                    value: '${progress.totalDeliveries}',
                    accent: AppColors.cyan,
                  ),
                ],
              ),
              Text('v1.0 · OFFLINE', style: AppText.label),
            ],
          ),
        ),
        SizedBox(height: compact ? 12 : 20),
      ],
    );
  }
}
