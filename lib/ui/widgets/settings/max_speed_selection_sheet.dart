import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../providers/theme_provider.dart';

class MaxSpeedSelectionSheet extends ConsumerWidget {
  const MaxSpeedSelectionSheet({super.key});

  static Future<void> show(BuildContext context) {
    HapticFeedback.selectionClick();
    return showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => const MaxSpeedSelectionSheet(),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final liveTheme = ref.watch(hudThemeProvider);
    final notifier = ref.read(themeConfigProvider.notifier);

    final isMetric = liveTheme.isMetric;
    final unitLabel = isMetric ? 'KM/H' : 'MPH';
    final currentMax = liveTheme.activeMaxGaugeSpeed;

    final presets = isMetric
        ? [100.0, 120.0, 140.0, 160.0, 180.0, 200.0, 220.0, 240.0, 260.0]
        : [70.0, 85.0, 100.0, 120.0, 140.0, 160.0, 180.0];

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
      decoration: BoxDecoration(
        color: liveTheme.isDarkMode
            ? const Color(0xFF16181E)
            : const Color(0xFFFFFFFF),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(
          color: liveTheme.isDarkMode
              ? const Color(0xFF353945)
              : const Color(0xFFE5E5EA),
          width: 1.2,
        ),
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 1. Grab Handle Bar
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

            // 2. Title & Close Button
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(7),
                      decoration: BoxDecoration(
                        color: liveTheme.speedNormal.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        Icons.shutter_speed_rounded,
                        color: liveTheme.speedNormal,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      'MAX SPEED SCALE',
                      style: liveTheme
                          .getTelemetryTextStyle(
                            fontSize: 16,
                            color: liveTheme.textColor,
                            fontWeight: FontWeight.bold,
                          )
                          .copyWith(letterSpacing: 0.8),
                    ),
                  ],
                ),
                IconButton(
                  icon: Icon(
                    Icons.close_rounded,
                    color: liveTheme.subtitleColor,
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // 3. Current Configured Value Display + Steppers
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: liveTheme.isDarkMode
                    ? const Color(0xFF1E2129)
                    : const Color(0xFFF6F7F9),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: liveTheme.cardBorderColor,
                  width: 1.0,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Gauge Max Limit',
                        style: TextStyle(
                          fontSize: 12,
                          color: liveTheme.subtitleColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            currentMax.toInt().toString(),
                            style: TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w900,
                              color: liveTheme.speedNormal,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            unitLabel,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.bold,
                              color: liveTheme.subtitleColor,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),

                  // Stepper buttons (-10 / +10)
                  Row(
                    children: [
                      _buildStepperButton(
                        icon: Icons.remove_rounded,
                        onTap: currentMax > 40
                            ? () {
                                HapticFeedback.selectionClick();
                                notifier.setMaxGaugeSpeed(
                                  maxSpeed: currentMax - 10,
                                  isMetric: isMetric,
                                );
                              }
                            : null,
                        theme: liveTheme,
                      ),
                      const SizedBox(width: 8),
                      _buildStepperButton(
                        icon: Icons.add_rounded,
                        onTap: currentMax < 350
                            ? () {
                                HapticFeedback.selectionClick();
                                notifier.setMaxGaugeSpeed(
                                  maxSpeed: currentMax + 10,
                                  isMetric: isMetric,
                                );
                              }
                            : null,
                        theme: liveTheme,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 4. Quick Preset Chips
            Text(
              'QUICK PRESETS',
              style: liveTheme
                  .getTelemetryTextStyle(
                    fontSize: 12,
                    color: liveTheme.subtitleColor,
                    fontWeight: FontWeight.bold,
                  )
                  .copyWith(letterSpacing: 0.8),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: presets.map((preset) {
                final isSelected = (currentMax - preset).abs() < 0.5;
                return ChoiceChip(
                  label: Text('${preset.toInt()} $unitLabel'),
                  selected: isSelected,
                  selectedColor: liveTheme.speedNormal,
                  backgroundColor: liveTheme.isDarkMode
                      ? const Color(0xFF222630)
                      : const Color(0xFFF0F2F6),
                  labelStyle: TextStyle(
                    color: isSelected
                        ? (liveTheme.isDarkMode ? Colors.black : Colors.white)
                        : liveTheme.textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                    side: BorderSide(
                      color: isSelected
                          ? liveTheme.speedNormal
                          : (liveTheme.isDarkMode
                                ? const Color(0xFF353945)
                                : const Color(0xFFE0E0E0)),
                    ),
                  ),
                  onSelected: (selected) {
                    if (selected) {
                      HapticFeedback.selectionClick();
                      notifier.setMaxGaugeSpeed(
                        maxSpeed: preset,
                        isMetric: isMetric,
                      );
                    }
                  },
                );
              }).toList(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepperButton({
    required IconData icon,
    required VoidCallback? onTap,
    required HudTheme theme,
  }) {
    final enabled = onTap != null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Ink(
          width: 38,
          height: 38,
          decoration: BoxDecoration(
            color: enabled
                ? (theme.isDarkMode
                      ? const Color(0xFF282C37)
                      : const Color(0xFFEAEBED))
                : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: theme.cardBorderColor.withValues(alpha: 0.5),
            ),
          ),
          child: Center(
            child: Icon(
              icon,
              size: 20,
              color: enabled ? theme.textColor : theme.subtitleColor.withValues(alpha: 0.3),
            ),
          ),
        ),
      ),
    );
  }
}
