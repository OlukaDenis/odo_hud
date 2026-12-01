import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/ride_mode_provider.dart';
import '../../../providers/theme_provider.dart';
import 'settings_section_primitives.dart';
import 'speed_thresholds_sheet.dart';

class SpeedAlertsCard extends ConsumerWidget {
  const SpeedAlertsCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);
    final config = ref.watch(themeConfigProvider);
    final activeRideMode = ref.watch(rideModeProvider).activeMode;
    final unit = config.isMetric ? 'km/h' : 'mph';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionLabel(text: 'Alerts', theme: theme),
        SettingsGroupCard(
          theme: theme,
          children: [
            SettingsRow(
              theme: theme,
              icon: Icons.notifications_active_outlined,
              title: 'Speed Limits',
              subtitle: activeRideMode.label,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    '${theme.warningThresholdKmh.toInt()}',
                    style: TextStyle(
                      color: theme.speedWarning,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  Text(
                    ' / ',
                    style: TextStyle(
                      color: theme.subtitleColor.withValues(alpha: 0.55),
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    '${theme.criticalThresholdKmh.toInt()}',
                    style: TextStyle(
                      color: theme.speedCritical,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                  const SizedBox(width: 4),
                  Text(
                    unit,
                    style: TextStyle(
                      color: theme.subtitleColor,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
              onTap: () => SpeedThresholdsSheet.show(context),
            ),
          ],
        ),
      ],
    );
  }
}
