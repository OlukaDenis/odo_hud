import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/ride_mode_provider.dart';
import '../../../providers/theme_provider.dart';
import 'distance_unit_selection_sheet.dart';
import 'max_speed_selection_sheet.dart';
import 'settings_section_primitives.dart';
import 'speed_unit_selection_sheet.dart';

class SpeedUnitCard extends ConsumerWidget {
  const SpeedUnitCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);
    final config = ref.watch(themeConfigProvider);
    final activeRideMode = ref.watch(rideModeProvider).activeMode;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionLabel(text: 'Units & Scale', theme: theme),
        SettingsGroupCard(
          theme: theme,
          children: [
            SettingsRow(
              theme: theme,
              icon: Icons.speed_rounded,
              title: 'Speed Unit',
              valueText: config.isMetric ? 'KM/H' : 'MPH',
              onTap: () => SpeedUnitSelectionSheet.show(context),
            ),
            SettingsRow(
              theme: theme,
              icon: Icons.shutter_speed_rounded,
              title: 'Max Speed Scale',
              subtitle: activeRideMode.label,
              valueText:
                  '${theme.activeMaxGaugeSpeed.toInt()} ${theme.isMetric ? 'km/h' : 'mph'}',
              onTap: () => MaxSpeedSelectionSheet.show(context),
            ),
            SettingsRow(
              theme: theme,
              icon: Icons.straighten_rounded,
              title: 'Distance Unit',
              valueText: config.distanceUnit == 'km' ? 'km' : 'm',
              onTap: () => DistanceUnitSelectionSheet.show(context),
            ),
          ],
        ),
      ],
    );
  }
}
