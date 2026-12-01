import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../providers/theme_provider.dart';
import 'settings_section_primitives.dart';

class AboutInfoCard extends ConsumerWidget {
  const AboutInfoCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);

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
              valueText: 'v1.0.0',
              showChevron: false,
            ),
          ],
        ),
      ],
    );
  }
}
