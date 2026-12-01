import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../providers/theme_provider.dart';
import '../../screens/permissions_screen.dart';
import 'settings_section_primitives.dart';

class PermissionsNavCard extends ConsumerWidget {
  const PermissionsNavCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SettingsSectionLabel(text: 'System', theme: theme),
        SettingsGroupCard(
          theme: theme,
          children: [
            SettingsRow(
              theme: theme,
              icon: Icons.verified_user_outlined,
              title: 'Permissions & Overlay',
              valueText: 'Manage',
              onTap: () {
                try {
                  context.push('/permissions');
                } catch (_) {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => const PermissionsScreen(),
                    ),
                  );
                }
              },
            ),
          ],
        ),
      ],
    );
  }
}
