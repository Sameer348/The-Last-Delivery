// Renders the app icon and launch-screen logo from the game's own
// LogoMark painter, so branding always matches the in-app emblem.
//
// Run from the project root:
//   flutter test tools/branding/render_branding_test.dart
//   sh tools/branding/install_branding.sh
//
// Writes build/branding/icon_1024.png and launch_{1,2,3}x.png, plus the
// 1024x500 store/README feature graphic to docs/feature_graphic.png.
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:the_last_delivery/app/theme.dart';
import 'package:the_last_delivery/widgets/logo_mark.dart';

/// Night sky, skyline with lit windows and rain, behind the emblem.
class _IconBackdrop extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final Rect r = Offset.zero & size;
    canvas.drawRect(
      r,
      Paint()
        ..shader = ui.Gradient.linear(
          r.topCenter,
          r.bottomCenter,
          const <Color>[
            Color(0xFF050916),
            Color(0xFF0E1440),
            Color(0xFF2A0F4A),
          ],
          const <double>[0, 0.6, 1],
        ),
    );
    // Horizon glow.
    canvas.drawCircle(
      Offset(size.width / 2, size.height * 0.95),
      size.width * 0.7,
      Paint()
        ..shader = ui.Gradient.radial(
          Offset(size.width / 2, size.height * 0.95),
          size.width * 0.7,
          <Color>[
            AppColors.magenta.withValues(alpha: 0.35),
            AppColors.magenta.withValues(alpha: 0),
          ],
        ),
    );
    // Skyline (deterministic).
    final math.Random rng = math.Random(2077);
    double x = -size.width * 0.02;
    while (x < size.width) {
      final double w = size.width * (0.07 + rng.nextDouble() * 0.09);
      final double h = size.height * (0.12 + rng.nextDouble() * 0.2);
      final Rect b = Rect.fromLTWH(x, size.height - h, w, h);
      canvas.drawRect(b, Paint()..color = const Color(0xFF070A1E));
      for (double wy = b.top + w * 0.2; wy < b.bottom; wy += w * 0.22) {
        for (
          double wx = b.left + w * 0.18;
          wx < b.right - w * 0.1;
          wx += w * 0.25
        ) {
          if (rng.nextDouble() < 0.35) {
            canvas.drawRect(
              Rect.fromLTWH(wx, wy, w * 0.09, w * 0.07),
              Paint()
                ..color = (rng.nextBool() ? AppColors.amber : AppColors.cyan)
                    .withValues(alpha: 0.55),
            );
          }
        }
      }
      x += w + size.width * 0.01;
    }
    // Rain.
    final Paint rain = Paint()
      ..color = const Color(0x4D9FD8FF)
      ..strokeWidth = size.width * 0.004
      ..strokeCap = StrokeCap.round;
    for (int i = 0; i < 70; i++) {
      final double rx = rng.nextDouble() * size.width;
      final double ry = rng.nextDouble() * size.height;
      final double l = size.height * (0.025 + rng.nextDouble() * 0.03);
      canvas.drawLine(Offset(rx, ry), Offset(rx - l * 0.2, ry - l), rain);
    }
  }

  @override
  bool shouldRepaint(_IconBackdrop oldDelegate) => false;
}

Future<void> _capture(
  WidgetTester tester,
  Widget child,
  Size logical,
  String path, {
  double pixelRatio = 1,
}) async {
  final GlobalKey key = GlobalKey();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: RepaintBoundary(
          key: key,
          child: SizedBox.fromSize(size: logical, child: child),
        ),
      ),
    ),
  );
  await tester.runAsync(() async {
    final RenderRepaintBoundary boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final ui.Image image = await boundary.toImage(pixelRatio: pixelRatio);
    final ByteData? png = await image.toByteData(
      format: ui.ImageByteFormat.png,
    );
    image.dispose();
    final File f = File(path)..createSync(recursive: true);
    f.writeAsBytesSync(png!.buffer.asUint8List());
  });
}

void main() {
  testWidgets('render branding', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 1200);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    await _capture(
      tester,
      Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CustomPaint(painter: _IconBackdrop()),
          const Align(
            alignment: Alignment(0.08, -0.18),
            child: LogoMark(size: 1024 * 0.74),
          ),
        ],
      ),
      const Size.square(1024),
      'build/branding/icon_1024.png',
    );
    for (final int scale in <int>[1, 2, 3]) {
      await _capture(
        tester,
        const LogoMark(size: 140),
        const Size.square(140),
        'build/branding/launch_${scale}x.png',
        pixelRatio: scale.toDouble(),
      );
    }
  });

  testWidgets('render feature graphic', (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1200, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // The test environment only has the Ahem font, so load real system
    // fonts (macOS) for the wordmark. Build-time tooling only.
    Future<void> load(String family, String path) async {
      final Uint8List bytes = File(path).readAsBytesSync();
      await (FontLoader(
        family,
      )..addFont(Future<ByteData>.value(ByteData.sublistView(bytes)))).load();
    }

    await tester.runAsync(() async {
      await load('Title', '/System/Library/Fonts/Supplemental/Arial Black.ttf');
      await load(
        'Label',
        '/System/Library/Fonts/Supplemental/DIN Alternate Bold.ttf',
      );
    });

    TextStyle label(double size, Color c, {double spacing = 4}) => TextStyle(
      fontFamily: 'Label',
      fontSize: size,
      color: c,
      letterSpacing: spacing,
    );

    await _capture(
      tester,
      Stack(
        fit: StackFit.expand,
        children: <Widget>[
          CustomPaint(painter: _IconBackdrop()),
          const Positioned(left: 40, top: 70, child: LogoMark(size: 330)),
          Positioned(
            left: 420,
            right: 40,
            top: 40,
            bottom: 130,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'THE LAST',
                  style: label(34, AppColors.purple, spacing: 16),
                ),
                Text(
                  'DELIVERY',
                  maxLines: 1,
                  softWrap: false,
                  style: TextStyle(
                    fontFamily: 'Title',
                    fontSize: 92,
                    height: 1.05,
                    color: AppColors.cyan,
                    shadows: <Shadow>[
                      Shadow(
                        color: AppColors.cyan.withValues(alpha: 0.7),
                        blurRadius: 28,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  'Neon cyberpunk courier racing',
                  style: label(30, AppColors.textPrimary, spacing: 1),
                ),
                const SizedBox(height: 26),
                Text(
                  '8 MISSIONS  /  5 BIKES  /  100% OFFLINE',
                  style: label(22, AppColors.amber, spacing: 3),
                ),
              ],
            ),
          ),
        ],
      ),
      const Size(1024, 500),
      'docs/feature_graphic.png',
    );
  });
}
