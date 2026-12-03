import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../models/speed_display_skin.dart';
import '../../providers/telemetry_provider.dart';
import '../../providers/theme_provider.dart';
import '../widgets/action_bar.dart';
import '../widgets/ride_mode_switch.dart';
import '../widgets/speed_display.dart';

/// Fullscreen minimal HUD dashboard.
/// Shows the dominant speed display, minimal distance and minutes cards,
/// floating HUD flip & exit controls, and a bottom trip control overlay
/// (Start when idle; Pause / Stop / Reset when recording).
class FullscreenDashboardScreen extends ConsumerStatefulWidget {
  const FullscreenDashboardScreen({super.key});

  @override
  ConsumerState<FullscreenDashboardScreen> createState() =>
      _FullscreenDashboardScreenState();
}

class _FullscreenDashboardScreenState
    extends ConsumerState<FullscreenDashboardScreen> {
  @override
  void initState() {
    super.initState();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    WakelockPlus.enable();
  }

  @override
  void dispose() {
    WakelockPlus.disable();
    SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    super.dispose();
  }

  void _quitFullscreen() {
    HapticFeedback.selectionClick();
    context.pop();
  }

  Future<void> _handleToggleRecording() async {
    final telemetry = ref.read(telemetryProvider);
    final notifier = ref.read(telemetryProvider.notifier);

    if (telemetry.isRecordingTrip) {
      await notifier.stopTripRecording();
    } else {
      await notifier.startTripRecording();
    }
  }

  void _confirmResetTrip() {
    final theme = ref.read(hudThemeProvider);
    HapticFeedback.selectionClick();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            theme.isDarkMode ? const Color(0xFF161616) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          side: theme.cardBorderSide,
        ),
        title: Row(
          children: [
            const Icon(
              Icons.warning_amber_rounded,
              color: AppColors.criticalRed,
              size: 22,
            ),
            const SizedBox(width: 8),
            Text(
              'Discard Trip?',
              style: TextStyle(
                color: theme.textColor,
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
          ],
        ),
        content: Text(
          'This will cancel the active recording and reset all trip counters to 0.',
          style: TextStyle(
            color: theme.subtitleColor,
            fontSize: 13.5,
            height: 1.4,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text(
              'Keep Riding',
              style: TextStyle(color: theme.subtitleColor),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.criticalRed,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              ),
            ),
            onPressed: () {
              Navigator.of(ctx).pop();
              HapticFeedback.heavyImpact();
              ref.read(telemetryProvider.notifier).resetTrip();
            },
            child: const Text(
              'Discard & Reset',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final telemetry = ref.watch(telemetryProvider);
    final theme = ref.watch(hudThemeProvider);
    final isMetric = theme.isMetric;

    final currentSpeed = isMetric
        ? telemetry.displaySpeedKmh
        : telemetry.displaySpeedMph;

    final String tripDist;
    final String tripDistUnit;
    if (theme.distanceUnit == 'm') {
      tripDist = (telemetry.tripDistanceKm * 1000).toStringAsFixed(0);
      tripDistUnit = 'M';
    } else {
      tripDist = isMetric
          ? telemetry.tripDistanceKm.toStringAsFixed(1)
          : telemetry.tripDistanceMiles.toStringAsFixed(1);
      tripDistUnit = isMetric ? 'KM' : 'MI';
    }

    final int minutes = telemetry.movingTimeSeconds ~/ 60;
    final String timeFormatted = UnitConverter.formatMovingTime(
      telemetry.movingTimeSeconds,
    );

    final actionBarOverlay = ActionBar(
      isRecordingTrip: telemetry.isRecordingTrip,
      onToggleRecording: _handleToggleRecording,
      isTripPaused: telemetry.isTripPaused,
      onTogglePause: () =>
          ref.read(telemetryProvider.notifier).togglePauseTripRecording(),
      onResetTrip: _confirmResetTrip,
      theme: theme,
    );

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      body: SafeArea(
        child: Transform(
          alignment: Alignment.center,
          transform: telemetry.isHudMirrored
              ? Matrix4.diagonal3Values(-1.0, 1.0, 1.0)
              : Matrix4.identity(),
          child: Stack(
            children: [
              // Main Speed & Minimal Counts Layout
              OrientationBuilder(
                builder: (context, orientation) {
                  final isLandscape = orientation == Orientation.landscape;

                  if (isLandscape) {
                    final isMapSkin = theme.speedSkin == SpeedDisplaySkin.map;
                    return Row(
                      children: [
                        Expanded(
                          flex: 13,
                          child: isMapSkin
                              ? Stack(
                                  children: [
                                    Positioned.fill(
                                      child: SpeedDisplay(
                                        currentSpeed: currentSpeed,
                                        speedKmh: telemetry.displaySpeedKmh,
                                        isMetric: isMetric,
                                        theme: theme,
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
                                      child: Center(
                                        child: SpeedDisplay(
                                          currentSpeed: currentSpeed,
                                          speedKmh: telemetry.displaySpeedKmh,
                                          isMetric: isMetric,
                                          theme: theme,
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.only(
                                        top: 4,
                                        bottom: 10,
                                      ),
                                      child: Center(
                                        child: RideModeSwitch(theme: theme),
                                      ),
                                    ),
                                  ],
                                ),
                        ),
                        Expanded(
                          flex: 7,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(12, 56, 16, 12),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                _buildMinimalCard(
                                  label: 'DISTANCE',
                                  value: tripDist,
                                  unit: tripDistUnit,
                                  icon: Icons.straighten_rounded,
                                  theme: theme,
                                ),
                                const SizedBox(height: 12),
                                _buildMinimalCard(
                                  label: 'MINUTES',
                                  value: '$minutes',
                                  unit: 'MIN ($timeFormatted)',
                                  icon: Icons.timer_outlined,
                                  theme: theme,
                                ),
                                const SizedBox(height: 12),
                                actionBarOverlay,
                              ],
                            ),
                          ),
                        ),
                      ],
                    );
                  }

                  // Portrait Layout with RideModeSwitch & Start / Pause / Reset Overlay
                  return Column(
                    children: [
                      Expanded(
                        flex: 7,
                        child: Stack(
                          children: [
                            Positioned.fill(
                              child: Center(
                                child: SpeedDisplay(
                                  currentSpeed: currentSpeed,
                                  speedKmh: telemetry.displaySpeedKmh,
                                  isMetric: isMetric,
                                  theme: theme,
                                ),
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
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                        child: Row(
                          children: [
                            Expanded(
                              child: _buildMinimalCard(
                                label: 'DISTANCE',
                                value: tripDist,
                                unit: tripDistUnit,
                                icon: Icons.straighten_rounded,
                                theme: theme,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: _buildMinimalCard(
                                label: 'MINUTES',
                                value: '$minutes',
                                unit: 'MIN ($timeFormatted)',
                                icon: Icons.timer_outlined,
                                theme: theme,
                              ),
                            ),
                          ],
                        ),
                      ),
                      actionBarOverlay,
                      const SizedBox(height: 8),
                    ],
                  );
                },
              ),

              // Top-Right Floating Controls (Flip HUD & Quit Fullscreen)
              Positioned(
                top: 10,
                right: 12,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: () {
                          HapticFeedback.selectionClick();
                          ref
                              .read(telemetryProvider.notifier)
                              .toggleHudMirror();
                        },
                        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                        child: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: telemetry.isHudMirrored
                                ? theme.speedNormal.withValues(alpha: 0.9)
                                : theme.cardBackgroundColor.withValues(
                                    alpha: 0.85,
                                  ),
                            borderRadius:
                                BorderRadius.circular(HudTheme.cardRadius),
                            border: Border.fromBorderSide(theme.cardBorderSide),
                          ),
                          child: Icon(
                            Icons.flip_rounded,
                            size: 19,
                            color: telemetry.isHudMirrored
                                ? Colors.black
                                : theme.subtitleColor,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        onTap: _quitFullscreen,
                        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: theme.cardBackgroundColor.withValues(
                              alpha: 0.88,
                            ),
                            borderRadius:
                                BorderRadius.circular(HudTheme.cardRadius),
                            border: Border.fromBorderSide(theme.cardBorderSide),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.fullscreen_exit_rounded,
                                size: 19,
                                color: theme.speedNormal,
                              ),
                              const SizedBox(width: 5),
                              Text(
                                'EXIT',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: theme.textColor,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 1.0,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMinimalCard({
    required String label,
    required String value,
    required String unit,
    required IconData icon,
    required HudTheme theme,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: theme.subtitleColor),
              const SizedBox(width: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: theme.subtitleColor,
                  letterSpacing: 1.1,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: theme.getTelemetryTextStyle(
                  fontSize: 24,
                  color: theme.textColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  unit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: theme.subtitleColor,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
