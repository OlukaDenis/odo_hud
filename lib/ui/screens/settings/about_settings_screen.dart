import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../providers/dashboard_tour_provider.dart';
import '../../../providers/navigation_tab_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/native_hud_service.dart';
import '../../widgets/settings/settings_section_primitives.dart';
import 'privacy_policy_screen.dart';
import 'terms_and_conditions_screen.dart';

final appVersionProvider = FutureProvider<String>((ref) {
  return NativeHudService.instance.getAppVersion();
});

class AboutSettingsScreen extends ConsumerWidget {
  const AboutSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);
    final version = ref.watch(appVersionProvider).valueOrNull ?? '1.0.14';

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        backgroundColor: theme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: Text(
          'About',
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
        children: [
          // Brand Identity & Short Description Card
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: theme.cardBackgroundColor,
              borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              border: Border.fromBorderSide(theme.cardBorderSide),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.asset(
                        'assets/app_icon.png',
                        width: 44,
                        height: 44,
                        fit: BoxFit.cover,
                        errorBuilder: (_, _, _) => Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: theme.speedNormal.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.speed_rounded,
                            color: theme.speedNormal,
                            size: 24,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'OdoHUD',
                            style: TextStyle(
                              color: theme.textColor,
                              fontSize: 17,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Version v$version',
                            style: TextStyle(
                              color: theme.subtitleColor,
                              fontSize: 12.5,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  'A glanceable, offline-first GPS odometer and Head-Up Display built for cars and motorbikes — with live speed skins, background route recording, floating HUD overlay, and local trip analytics.',
                  style: TextStyle(
                    color: theme.subtitleColor,
                    fontSize: 13.5,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),

          SettingsSectionLabel(text: 'Information & Help', theme: theme),
          SettingsGroupCard(
            theme: theme,
            children: [
              SettingsRow(
                theme: theme,
                icon: Icons.privacy_tip_outlined,
                title: 'Privacy Policy',
                onTap: () {
                  try {
                    context.push('/settings/privacy-policy');
                  } catch (_) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const PrivacyPolicyScreen(),
                      ),
                    );
                  }
                },
              ),
              SettingsRow(
                theme: theme,
                icon: Icons.description_outlined,
                title: 'Terms & Conditions',
                onTap: () {
                  try {
                    context.push('/settings/terms-and-conditions');
                  } catch (_) {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const TermsAndConditionsScreen(),
                      ),
                    );
                  }
                },
              ),
              SettingsRow(
                theme: theme,
                icon: Icons.explore_outlined,
                title: 'Replay App Tour',
                onTap: () {
                  final tourNotifier = ref.read(dashboardTourProvider.notifier);
                  ref.read(mainTabProvider.notifier).state = 0;
                  SystemChrome.setEnabledSystemUIMode(
                    SystemUiMode.immersiveSticky,
                  );
                  try {
                    context.go('/dashboard');
                  } catch (_) {
                    Navigator.of(context).popUntil((r) => r.isFirst);
                  }
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    tourNotifier.replayTour();
                  });
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}
