import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/theme_provider.dart';
import '../../../services/native_hud_service.dart';
import 'settings_section_primitives.dart';

final _appVersionProvider = FutureProvider<String>((ref) {
  return NativeHudService.instance.getAppVersion();
});

class AboutInfoCard extends ConsumerWidget {
  const AboutInfoCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);
    final versionAsync = ref.watch(_appVersionProvider);
    final version = versionAsync.valueOrNull ?? '1.0.14';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionLabel(text: 'About', theme: theme),
        SettingsGroupCard(
          theme: theme,
          children: [
            SettingsRow(
              theme: theme,
              icon: Icons.info_outline_rounded,
              title: 'OdoHUD',
              valueText: 'v$version',
              showChevron: false,
            ),
          ],
        ),
      ],
    );
  }
}
