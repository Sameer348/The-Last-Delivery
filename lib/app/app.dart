import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/audio_service.dart';
import '../services/storage_service.dart';
import 'app_services.dart';
import 'routes.dart';
import 'theme.dart';

class LastDeliveryApp extends StatelessWidget {
  const LastDeliveryApp({
    super.key,
    required this.storage,
    required this.audio,
  });

  final StorageService storage;
  final AudioService audio;

  @override
  Widget build(BuildContext context) {
    return AppServices(
      storage: storage,
      audio: audio,
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: AppTheme.overlayStyle,
        child: MaterialApp(
          title: 'The Last Delivery',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark(),
          themeMode: ThemeMode.dark,
          initialRoute: AppRoutes.splash,
          onGenerateRoute: AppRoutes.onGenerateRoute,
          navigatorObservers: <NavigatorObserver>[AppRoutes.observer],
          // Clamp extreme Dynamic Type sizes so chamfered buttons never clip,
          // while still honouring the user's preference.
          builder: (BuildContext context, Widget? child) {
            final MediaQueryData mq = MediaQuery.of(context);
            return MediaQuery(
              data: mq.copyWith(
                textScaler: mq.textScaler.clamp(maxScaleFactor: 1.3),
              ),
              child: child ?? const SizedBox.shrink(),
            );
          },
        ),
      ),
    );
  }
}
