import 'package:flutter/material.dart';
import '../../core/theme/hud_theme.dart';
import '../../models/speed_display_skin.dart';
import '../../models/telemetry_state.dart';
import 'auxiliary_grid.dart';
import 'ride_mode_switch.dart';
import 'speed_display.dart';

class DashboardLandscapeLayout extends StatelessWidget {
  final TelemetryState telemetry;
  final HudTheme theme;
  final bool isMetric;
  final bool isLandscape;
  final Widget actionBar;
  final VoidCallback onToggleHud;
  final VoidCallback onToggleOrientation;
  final VoidCallback? onSelectSkin;

  const DashboardLandscapeLayout({
    super.key,
    required this.telemetry,
    required this.theme,
    required this.isMetric,
    required this.isLandscape,
    required this.actionBar,
    required this.onToggleHud,
    required this.onToggleOrientation,
    this.onSelectSkin,
  });

  @override
  Widget build(BuildContext context) {
    final currentSpeed = isMetric
        ? telemetry.displaySpeedKmh
        : telemetry.displaySpeedMph;
    final isMapSkin = theme.speedSkin == SpeedDisplaySkin.map;

    return Row(
      children: [
        // Left 3/4 (75%): Speedometer / Map Skin + Non-overlapping Ride Mode Switch
        Expanded(
          flex: 3,
          child: isMapSkin
              ? Stack(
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
                      top: 10,
                      left: 0,
                      right: 0,
                      child: Center(
                        child: RideModeSwitch(theme: theme),
                      ),
                    ),
                  ],
                )
              : Column(
                  children: [
                    Expanded(
                      child: SpeedDisplay(
                        currentSpeed: currentSpeed,
                        speedKmh: telemetry.displaySpeedKmh,
                        isMetric: isMetric,
                        theme: theme,
                        onTap: onSelectSkin,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.only(top: 4, bottom: 8),
                      child: Center(
                        child: RideModeSwitch(theme: theme),
                      ),
                    ),
                  ],
                ),
        ),

        // Right 1/4 (25%): Compact 2×2 Telemetry Grid + Action Bar
        Expanded(
          flex: 1,
          child: Column(
            children: [
              Expanded(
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
              actionBar,
            ],
          ),
        ),
      ],
    );
  }
}
