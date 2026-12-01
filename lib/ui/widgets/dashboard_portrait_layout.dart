import 'package:flutter/material.dart';
import '../../core/theme/hud_theme.dart';
import '../../models/telemetry_state.dart';
import 'auxiliary_grid.dart';
import 'ride_mode_switch.dart';
import 'speed_display.dart';

class DashboardPortraitLayout extends StatelessWidget {
  final TelemetryState telemetry;
  final HudTheme theme;
  final bool isMetric;
  final bool isLandscape;
  final VoidCallback onToggleHud;
  final VoidCallback onToggleOrientation;
  final VoidCallback? onSelectSkin;
  final GlobalKey? speedTourKey;
  final GlobalKey? rideModeTourKey;
  final GlobalKey? telemetryGridTourKey;

  const DashboardPortraitLayout({
    super.key,
    required this.telemetry,
    required this.theme,
    required this.isMetric,
    required this.isLandscape,
    required this.onToggleHud,
    required this.onToggleOrientation,
    this.onSelectSkin,
    this.speedTourKey,
    this.rideModeTourKey,
    this.telemetryGridTourKey,
  });

  @override
  Widget build(BuildContext context) {
    final currentSpeed = isMetric
        ? telemetry.displaySpeedKmh
        : telemetry.displaySpeedMph;

    return Column(
      children: [
        // Dominant Speedometer / Map Skin + Floating Ride Mode Switch
        Expanded(
          child: Stack(
            children: [
              Positioned.fill(
                child: KeyedSubtree(
                  key: speedTourKey,
                  child: SpeedDisplay(
                    currentSpeed: currentSpeed,
                    speedKmh: telemetry.displaySpeedKmh,
                    isMetric: isMetric,
                    theme: theme,
                    onTap: onSelectSkin,
                  ),
                ),
              ),
              Positioned(
                bottom: 12,
                left: 0,
                right: 0,
                child: Center(
                  child: KeyedSubtree(
                    key: rideModeTourKey,
                    child: RideModeSwitch(theme: theme),
                  ),
                ),
              ),
            ],
          ),
        ),

        // Compact 3-Metric Single-Row Strip (Distance | Time | Max Speed)
        KeyedSubtree(
          key: telemetryGridTourKey,
          child: AuxiliaryGrid(
            telemetry: telemetry,
            theme: theme,
            isMetric: isMetric,
            isHudMirrored: telemetry.isHudMirrored,
            onToggleHud: onToggleHud,
            isLandscape: isLandscape,
            onToggleOrientation: onToggleOrientation,
          ),
        ),
      ],
    );
  }
}
