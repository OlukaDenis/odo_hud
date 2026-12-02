import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../providers/sync_provider.dart';
import '../../providers/theme_provider.dart';
import '../widgets/settings/data_backup_card.dart';
import '../widgets/settings/permissions_nav_card.dart';
import '../widgets/settings/settings_section_primitives.dart';
import '../widgets/settings/speed_alerts_card.dart';
import '../widgets/settings/speed_calibration_card.dart';
import 'settings/about_settings_screen.dart';
import 'settings/display_settings_screen.dart';
import 'settings/linked_devices_screen.dart';
import 'settings/units_settings_screen.dart';

class SettingsScreen extends ConsumerWidget {
  final bool embeddedInShell;

  const SettingsScreen({super.key, this.embeddedInShell = false});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);
    final config = ref.watch(themeConfigProvider);
    final version = ref.watch(appVersionProvider).valueOrNull ?? '1.0.14';

    final unitsSummary =
        '${config.isMetric ? 'KM/H' : 'MPH'} · ${config.distanceUnit}';
    final displaySummary =
        '${theme.speedSkin.label} · ${theme.isDarkMode ? 'Dark' : 'Light'}';

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        backgroundColor: theme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        automaticallyImplyLeading: !embeddedInShell,
        title: Text(
          'Settings',
          style: theme.getTelemetryTextStyle(
            fontSize: 19.0,
            color: theme.textColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        leading: embeddedInShell
            ? null
            : IconButton(
                icon: Icon(
                  Icons.arrow_back_ios_new_rounded,
                  color: theme.textColor,
                  size: 19,
                ),
                onPressed: () {
                  HapticFeedback.selectionClick();
                  Navigator.of(context).pop();
                },
              ),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          SettingsSectionLabel(text: 'Preferences', theme: theme),
          SettingsGroupCard(
            theme: theme,
            children: [
              SettingsRow(
                theme: theme,
                icon: Icons.straighten_rounded,
                title: 'Units',
                valueText: unitsSummary,
                onTap: () {
                  try {
                    context.push('/settings/units');
                  } catch (_) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const UnitsSettingsScreen(),
                      ),
                    );
                  }
                },
              ),
              SettingsRow(
                theme: theme,
                icon: Icons.palette_outlined,
                title: 'Display',
                valueText: displaySummary,
                onTap: () {
                  try {
                    context.push('/settings/display');
                  } catch (_) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const DisplaySettingsScreen(),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 18),

          const SpeedCalibrationCard(),
          const SizedBox(height: 18),

          const SpeedAlertsCard(),
          const SizedBox(height: 18),

          const PermissionsNavCard(),
          const SizedBox(height: 18),

          const DataBackupCard(),
          const SizedBox(height: 18),

          SettingsSectionLabel(text: 'Companion Web Portal', theme: theme),
          SettingsGroupCard(
            theme: theme,
            children: [
              SettingsRow(
                theme: theme,
                icon: Icons.devices_rounded,
                title: 'Linked Web Portals',
                valueText: '${ref.watch(syncProvider).companions.length} linked',
                onTap: () {
                  try {
                    context.push('/settings/linked-devices');
                  } catch (_) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const LinkedDevicesScreen(),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 18),

          SettingsSectionLabel(text: 'About', theme: theme),
          SettingsGroupCard(
            theme: theme,
            children: [
              SettingsRow(
                theme: theme,
                icon: Icons.info_outline_rounded,
                title: 'About OdoHUD',
                valueText: 'v$version',
                onTap: () {
                  try {
                    context.push('/settings/about');
                  } catch (_) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const AboutSettingsScreen(),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
