import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../models/ride_mode.dart';
import '../../../providers/ride_mode_provider.dart';
import '../../../providers/theme_provider.dart';

class SpeedThresholdsSheet extends ConsumerStatefulWidget {
  const SpeedThresholdsSheet({super.key});

  static Future<void> show(BuildContext context) {
    HapticFeedback.selectionClick();
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => const SpeedThresholdsSheet(),
    );
  }

  @override
  ConsumerState<SpeedThresholdsSheet> createState() =>
      _SpeedThresholdsSheetState();
}

class _SpeedThresholdsSheetState extends ConsumerState<SpeedThresholdsSheet> {
  late RideMode _selectedMode;

  @override
  void initState() {
    super.initState();
    _selectedMode = ref.read(rideModeProvider).activeMode;
  }

  @override
  Widget build(BuildContext context) {
    final liveTheme = ref.watch(hudThemeProvider);
    final liveConfig = ref.watch(themeConfigProvider);
    final rideModeState = ref.watch(rideModeProvider);
    final rideModeNotifier = ref.read(rideModeProvider.notifier);

    final profile = rideModeState.profileFor(_selectedMode);
    final isMetric = liveConfig.isMetric;
    final unit = isMetric ? 'km/h' : 'mph';

    final double minWarn = isMetric ? 30.0 : 20.0;
    final double maxWarn = isMetric ? 180.0 : 110.0;
    final double minCrit = isMetric ? 50.0 : 35.0;
    final double maxCrit = isMetric ? 220.0 : 140.0;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      decoration: BoxDecoration(
        color: liveTheme.isDarkMode
            ? const Color(0xFF161618)
            : const Color(0xFFFFFFFF),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
        border: Border.fromBorderSide(liveTheme.cardBorderSide),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: liveTheme.isDarkMode ? Colors.white24 : Colors.black26,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'SPEED ALERTS',
                  style: liveTheme
                      .getTelemetryTextStyle(
                        fontSize: 16,
                        color: liveTheme.textColor,
                        fontWeight: FontWeight.bold,
                      )
                      .copyWith(letterSpacing: 0.8),
                ),
                IconButton(
                  icon: Icon(Icons.close_rounded, color: liveTheme.subtitleColor),
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            Text(
              'Configure speed warning boundaries independently for Car and Motorbike',
              style: TextStyle(fontSize: 12, color: liveTheme.subtitleColor),
            ),
            const SizedBox(height: 14),

            // Car / Motorbike Mode Tabs
            _buildModeTabs(liveTheme),
            const SizedBox(height: 16),

            // Quick Presets
            Row(
              children: [
                _buildPresetButton(
                  label: 'City',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    rideModeNotifier.updateSpeedThresholds(
                      mode: _selectedMode,
                      warningKmh: isMetric ? 50.0 : 30.0,
                      criticalKmh: isMetric ? 70.0 : 45.0,
                    );
                  },
                  theme: liveTheme,
                ),
                const SizedBox(width: 8),
                _buildPresetButton(
                  label: 'Highway',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    rideModeNotifier.updateSpeedThresholds(
                      mode: _selectedMode,
                      warningKmh: isMetric ? 100.0 : 65.0,
                      criticalKmh: isMetric ? 130.0 : 80.0,
                    );
                  },
                  theme: liveTheme,
                ),
                const SizedBox(width: 8),
                _buildPresetButton(
                  label: 'Autobahn',
                  onTap: () {
                    HapticFeedback.selectionClick();
                    rideModeNotifier.updateSpeedThresholds(
                      mode: _selectedMode,
                      warningKmh: isMetric ? 140.0 : 85.0,
                      criticalKmh: isMetric ? 180.0 : 110.0,
                    );
                  },
                  theme: liveTheme,
                ),
              ],
            ),
            const SizedBox(height: 22),

            // 1. Warning Threshold Slider
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Warning Speed Threshold',
                  style: TextStyle(
                    color: liveTheme.textColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '${profile.warningThresholdKmh.toInt()} $unit',
                  style: TextStyle(
                    color: liveTheme.speedWarning,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            Slider(
              value: profile.warningThresholdKmh.clamp(minWarn, maxWarn),
              min: minWarn,
              max: maxWarn,
              divisions: (maxWarn - minWarn).toInt(),
              activeColor: liveTheme.speedWarning,
              inactiveColor:
                  liveTheme.isDarkMode ? Colors.white24 : Colors.black12,
              onChanged: (val) => rideModeNotifier.updateSpeedThresholds(
                mode: _selectedMode,
                warningKmh: val.roundToDouble(),
              ),
            ),
            const SizedBox(height: 14),

            // 2. Critical Threshold Slider
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Critical Speed Threshold',
                  style: TextStyle(
                    color: liveTheme.textColor,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                Text(
                  '${profile.criticalThresholdKmh.toInt()} $unit',
                  style: TextStyle(
                    color: liveTheme.speedCritical,
                    fontWeight: FontWeight.bold,
                    fontSize: 16,
                  ),
                ),
              ],
            ),
            Slider(
              value: profile.criticalThresholdKmh.clamp(minCrit, maxCrit),
              min: minCrit,
              max: maxCrit,
              divisions: (maxCrit - minCrit).toInt(),
              activeColor: liveTheme.speedCritical,
              inactiveColor:
                  liveTheme.isDarkMode ? Colors.white24 : Colors.black12,
              onChanged: (val) => rideModeNotifier.updateSpeedThresholds(
                mode: _selectedMode,
                criticalKmh: val.roundToDouble(),
              ),
            ),
            const SizedBox(height: 16),

            // Done Button
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: liveTheme.speedNormal,
                  foregroundColor:
                      ThemeData.estimateBrightnessForColor(
                                  liveTheme.speedNormal) ==
                              Brightness.dark
                          ? Colors.white
                          : Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  ),
                ),
                onPressed: () => Navigator.of(context).pop(),
                child: const Text(
                  'Save & Apply',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModeTabs(HudTheme theme) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: Row(
        children: RideMode.values.map((mode) {
          final selected = _selectedMode == mode;
          final activeFg =
              ThemeData.estimateBrightnessForColor(theme.speedNormal) ==
                      Brightness.dark
                  ? Colors.white
                  : Colors.black;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _selectedMode = mode);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: selected ? theme.speedNormal : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      mode.icon,
                      size: 16,
                      color: selected ? activeFg : theme.subtitleColor,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      mode.label,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: selected ? activeFg : theme.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildPresetButton({
    required String label,
    required VoidCallback onTap,
    required HudTheme theme,
  }) {
    return Expanded(
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          padding: const EdgeInsets.symmetric(vertical: 8),
          side: theme.cardBorderSide,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          ),
        ),
        onPressed: onTap,
        child: Text(
          label,
          style: TextStyle(
            color: theme.textColor,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }
}
