import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/theme_provider.dart';
import '../widgets/settings/about_info_card.dart';
import '../widgets/settings/appearance_theme_card.dart';
import '../widgets/settings/data_backup_card.dart';
import '../widgets/settings/permissions_nav_card.dart';
import '../widgets/settings/speed_alerts_card.dart';
import '../widgets/settings/speed_calibration_card.dart';
import '../widgets/settings/speed_unit_card.dart';

class SettingsScreen extends ConsumerWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        backgroundColor: theme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: Text(
          'Settings',
          style: theme.getTelemetryTextStyle(
            fontSize: 19.0,
            color: theme.textColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        leading: IconButton(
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
        children: const [
          SpeedUnitCard(),
          SizedBox(height: 18),
          SpeedCalibrationCard(),
          SizedBox(height: 18),
          AppearanceThemeCard(),
          SizedBox(height: 18),
          SpeedAlertsCard(),
          SizedBox(height: 18),
          PermissionsNavCard(),
          SizedBox(height: 18),
          DataBackupCard(),
          SizedBox(height: 18),
          AboutInfoCard(),
        ],
      ),
    );
  }
}
