import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/constants/app_colors.dart';
import 'core/utils/unit_converter.dart';
import 'providers/floating_hud_provider.dart';
import 'providers/ride_mode_provider.dart';
import 'providers/telemetry_provider.dart';
import 'providers/theme_provider.dart';
import 'routing/app_router.dart';
import 'services/foreground_service.dart';
import 'services/native_hud_service.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Ensure system navigation bar and status bar match AMOLED dark styling
  SystemChrome.setSystemUIOverlayStyle(
    const SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: Brightness.light,
      systemNavigationBarColor: AppColors.amoledBlack,
      systemNavigationBarIconBrightness: Brightness.light,
    ),
  );

  // Initialize background foreground task manager
  await ForegroundServiceManager.instance.init();

  runApp(
    const ProviderScope(
      child: OdoHudApp(),
    ),
  );
}

class OdoHudApp extends ConsumerStatefulWidget {
  const OdoHudApp({super.key});

  @override
  ConsumerState<OdoHudApp> createState() => _OdoHudAppState();
}

class _OdoHudAppState extends ConsumerState<OdoHudApp>
    with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(_maybeShowFloatingOverlay());
    } else if (state == AppLifecycleState.resumed) {
      unawaited(NativeHudService.instance.hideOverlay());
    }
  }

  Future<void> _maybeShowFloatingOverlay() async {
    final telemetry = ref.read(telemetryProvider);
    final floatingEnabled = ref.read(floatingHudProvider);
    if (!telemetry.isRecordingTrip || !floatingEnabled) return;

    final granted = await NativeHudService.instance.hasOverlayPermission();
    if (!granted) return;

    final theme = ref.read(hudThemeProvider);
    final rideMode = ref.read(rideModeProvider);
    final isMetric = theme.isMetric;
    final speedVal =
        isMetric ? telemetry.displaySpeedKmh : telemetry.displaySpeedMph;
    final speedColor = theme.getSpeedColor(telemetry.displaySpeedKmh);

    await NativeHudService.instance.showOverlay(
      speed: speedVal.round().toString(),
      unit: isMetric ? 'KM/H' : 'MPH',
      time: UnitConverter.formatCompactTime(telemetry.movingTimeSeconds),
      mode: rideMode.activeMode.name,
      speedColor: speedColor.toARGB32(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(hudThemeProvider);
    final router = ref.watch(appRouterProvider);

    return MaterialApp.router(
      title: 'OdoHUD',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.dark,
      darkTheme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: theme.backgroundColor,
        fontFamily: theme.fontFamily,
        colorScheme: ColorScheme.dark(
          surface: theme.cardBackgroundColor,
          primary: theme.speedNormal,
          secondary: theme.speedWarning,
          error: theme.speedCritical,
        ),
      ),
      routerConfig: router,
    );
  }
}
