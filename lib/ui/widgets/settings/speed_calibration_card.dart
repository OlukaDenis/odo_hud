import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/speed_calibration_provider.dart';
import '../../../providers/theme_provider.dart';
import 'settings_section_primitives.dart';
import 'speed_calibration_sheet.dart';

class SpeedCalibrationCard extends ConsumerWidget {
  const SpeedCalibrationCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);
    final calibration = ref.watch(speedCalibrationProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionLabel(text: 'Calibration', theme: theme),
        SettingsGroupCard(
          theme: theme,
          children: [
            SettingsRow(
              theme: theme,
              icon: Icons.tune_rounded,
              title: 'Speed Offset',
              valueText:
                  calibration.isEnabled ? calibration.summaryText : 'True GPS',
              valueColor:
                  calibration.isEnabled ? theme.speedNormal : theme.subtitleColor,
              onTap: () => SpeedCalibrationSheet.show(context),
            ),
          ],
        ),
      ],
    );
  }
}
