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

  const DashboardPortraitLayout({
    super.key,
    required this.telemetry,
    required this.theme,
    required this.isMetric,
    required this.isLandscape,
    required this.onToggleHud,
    required this.onToggleOrientation,
    this.onSelectSkin,
  });

  @override
  Widget build(BuildContext context) {
    final currentSpeed = isMetric
        ? telemetry.displaySpeedKmh
        : telemetry.displaySpeedMph;

    return Column(
      children: [
        // Upper 3/4 (75%): Dominant Speedometer / Map Skin + Floating Ride Mode Switch
        Expanded(
          flex: 3,
          child: Stack(
            children: [
              Positioned.fill(
                child: SpeedDisplay(
                  currentSpeed: currentSpeed,
                  speedKmh: telemetry.displaySpeedKmh,
                  isMetric: isMetric,
                  theme: theme,
                  onTap: onSelectSkin,
                ),
              ),
              Positioned(
                bottom: 12,
                left: 0,
                right: 0,
                child: Center(
                  child: RideModeSwitch(theme: theme),
                ),
              ),
            ],
          ),
        ),

        // Lower 1/4 (25%): Compact 2×2 Telemetry Cards Grid
        Expanded(
          flex: 1,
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
