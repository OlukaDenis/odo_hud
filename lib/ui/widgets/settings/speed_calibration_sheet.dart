import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../models/speed_calibration_config.dart';
import '../../../providers/speed_calibration_provider.dart';
import '../../../providers/theme_provider.dart';

class SpeedCalibrationSheet extends ConsumerWidget {
  const SpeedCalibrationSheet({super.key});

  static Future<void> show(BuildContext context) {
    HapticFeedback.selectionClick();
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => const SpeedCalibrationSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);
    final calibration = ref.watch(speedCalibrationProvider);
    final notifier = ref.read(speedCalibrationProvider.notifier);
    final isMetric = theme.isMetric;
    final unit = isMetric ? 'km/h' : 'mph';

    final double bench50 = isMetric ? 50.0 : 30.0;
    final double bench100 = isMetric ? 100.0 : 60.0;
    final double disp50 =
        calibration.isEnabled ? calibration.apply(bench50) : bench50;
    final double disp100 =
        calibration.isEnabled ? calibration.apply(bench100) : bench100;

    final sheetBg =
        theme.isDarkMode ? const Color(0xFF11141B) : const Color(0xFFFFFFFF);
    final dividerColor = theme.textColor.withValues(
      alpha: theme.isDarkMode ? 0.08 : 0.07,
    );
    final accent = theme.speedNormal;

    return SafeArea(
      top: false,
      child: Container(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.88,
        ),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
        decoration: BoxDecoration(
          color: sheetBg,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(18)),
          border: Border(
            top: BorderSide(color: theme.cardBorderColor, width: 0.9),
          ),
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle
              Center(
                child: Container(
                  width: 38,
                  height: 4,
                  decoration: BoxDecoration(
                    color: theme.textColor.withValues(alpha: 0.18),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Header
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Speed Calibration',
                          style: theme.getTelemetryTextStyle(
                            fontSize: 19,
                            color: theme.textColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Match dash speedometer or aftermarket tire sizing',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: theme.subtitleColor,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    visualDensity: VisualDensity.compact,
                    icon: Icon(
                      Icons.close_rounded,
                      color: theme.subtitleColor,
                      size: 20,
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              // Master Enable Toggle
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  border: Border.fromBorderSide(theme.cardBorderSide),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Enable Speed Calibration',
                            style: TextStyle(
                              color: theme.textColor,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 1),
                          Text(
                            calibration.isEnabled
                                ? calibration.summaryText
                                : 'Using True GPS Speed',
                            style: TextStyle(
                              color: theme.subtitleColor,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Switch.adaptive(
                      value: calibration.isEnabled,
                      activeTrackColor: accent.withValues(alpha: 0.45),
                      activeThumbColor: accent,
                      onChanged: (val) {
                        HapticFeedback.selectionClick();
                        notifier.setEnabled(val);
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Presets
              Text(
                'PRESETS',
                style: TextStyle(
                  color: theme.subtitleColor.withValues(alpha: 0.72),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.9,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _presetChip(
                    label: 'True GPS (0%)',
                    selected: !calibration.isEnabled ||
                        (calibration.percentageOffset == 0 &&
                            calibration.fixedOffsetKmh == 0),
                    theme: theme,
                    onTap: () => notifier.applyPreset(
                      SpeedCalibrationConfig.gpsTrue,
                    ),
                  ),
                  _presetChip(
                    label: 'Factory +5%',
                    selected: calibration.isEnabled &&
                        calibration.percentageOffset == 5.0 &&
                        calibration.fixedOffsetKmh == 0.0,
                    theme: theme,
                    onTap: () => notifier.applyPreset(
                      SpeedCalibrationConfig.factoryPlus5,
                    ),
                  ),
                  _presetChip(
                    label: 'Factory +8%',
                    selected: calibration.isEnabled &&
                        calibration.percentageOffset == 8.0 &&
                        calibration.fixedOffsetKmh == 0.0,
                    theme: theme,
                    onTap: () => notifier.applyPreset(
                      SpeedCalibrationConfig.factoryPlus8,
                    ),
                  ),
                  _presetChip(
                    label: 'UNECE (+7% + 2 km/h)',
                    selected: calibration.isEnabled &&
                        calibration.percentageOffset == 7.0 &&
                        calibration.fixedOffsetKmh == 2.0,
                    theme: theme,
                    onTap: () => notifier.applyPreset(
                      SpeedCalibrationConfig.uneceReg39,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Live Simulation Preview
              Text(
                'LIVE PREVIEW',
                style: TextStyle(
                  color: theme.subtitleColor.withValues(alpha: 0.72),
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.9,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  border: Border.fromBorderSide(theme.cardBorderSide),
                ),
                child: IntrinsicHeight(
                  child: Row(
                    children: [
                      Expanded(
                        child: _previewCell(
                          gps: '${bench50.toInt()}',
                          hud: '${disp50.round()} $unit',
                          theme: theme,
                        ),
                      ),
                      Container(width: 0.7, color: dividerColor),
                      Expanded(
                        child: _previewCell(
                          gps: '${bench100.toInt()}',
                          hud: '${disp100.round()} $unit',
                          theme: theme,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),

              // Sliders Card
              Container(
                padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  border: Border.fromBorderSide(theme.cardBorderSide),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Percentage Offset',
                          style: TextStyle(
                            color: theme.textColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${calibration.percentageOffset >= 0 ? '+' : ''}${calibration.percentageOffset.toStringAsFixed(1)}%',
                          style: TextStyle(
                            color: accent,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: calibration.percentageOffset.clamp(-15.0, 15.0),
                      min: -15.0,
                      max: 15.0,
                      divisions: 60,
                      activeColor: accent,
                      inactiveColor: theme.textColor.withValues(alpha: 0.14),
                      onChanged: (val) => notifier.setPercentageOffset(val),
                    ),
                    Divider(height: 12, thickness: 0.7, color: dividerColor),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Fixed Offset',
                          style: TextStyle(
                            color: theme.textColor,
                            fontSize: 13.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          '${calibration.fixedOffsetKmh >= 0 ? '+' : ''}${calibration.fixedOffsetKmh.toStringAsFixed(1)} km/h',
                          style: TextStyle(
                            color: accent,
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                      ],
                    ),
                    Slider(
                      value: calibration.fixedOffsetKmh.clamp(-10.0, 10.0),
                      min: -10.0,
                      max: 10.0,
                      divisions: 40,
                      activeColor: accent,
                      inactiveColor: theme.textColor.withValues(alpha: 0.14),
                      onChanged: (val) => notifier.setFixedOffsetKmh(val),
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

  Widget _presetChip({
    required String label,
    required bool selected,
    required HudTheme theme,
    required VoidCallback onTap,
  }) {
    final accent = theme.speedNormal;
    final onAccent =
        accent.computeLuminance() > 0.5 ? Colors.black : Colors.white;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: selected ? accent : theme.cardBackgroundColor,
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          border: selected ? null : Border.fromBorderSide(theme.cardBorderSide),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: selected ? onAccent : theme.textColor,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  Widget _previewCell({
    required String gps,
    required String hud,
    required HudTheme theme,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'GPS $gps',
          style: TextStyle(
            color: theme.subtitleColor,
            fontSize: 11,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
        const SizedBox(height: 3),
        Text(
          hud,
          style: TextStyle(
            color: theme.textColor,
            fontSize: 16,
            fontWeight: FontWeight.w700,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ],
    );
  }
}
