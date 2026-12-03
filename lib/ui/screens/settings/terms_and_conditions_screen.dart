import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../providers/theme_provider.dart';

class TermsAndConditionsScreen extends ConsumerWidget {
  const TermsAndConditionsScreen({super.key});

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
          'Terms & Conditions',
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
          _buildSection(
            theme: theme,
            title: 'Road Safety & Hands-Free Use',
            body:
                'Never configure settings, scan QR codes, or interact with OdoHUD while your vehicle is moving. Always mount your phone securely and obey local traffic and distracted-driving laws.',
          ),
          const SizedBox(height: 12),
          _buildSection(
            theme: theme,
            title: 'GPS Speed & Odometer Disclaimer',
            body:
                'OdoHUD estimates speed, distance, and routes using your device\'s GPS and motion sensors, which may be affected by tunnels, tall buildings, or weather. OdoHUD is for informational purposes only and is not a certified replacement for your vehicle\'s factory speedometer or odometer.',
          ),
          const SizedBox(height: 12),
          _buildSection(
            theme: theme,
            title: 'Windshield HUD Reflection Safety',
            body:
                'When using HUD mirror mode, place your device on a non-slip surface where it does not obstruct your view of the road, interfere with airbags, or move during sudden braking.',
          ),
          const SizedBox(height: 12),
          _buildSection(
            theme: theme,
            title: 'Companion Web Portal & Backups',
            body:
                'Only link OdoHUD to trusted personal browsers. Linked browsers automatically sign out after 14 days if the mobile app is not opened. Because your phone is the source of truth, you are responsible for exporting CSV or GPX backups if you wish to keep long-term copies.',
          ),
          const SizedBox(height: 12),
          _buildSection(
            theme: theme,
            title: 'Limitation of Liability',
            body:
                'OdoHUD is provided "as is" without warranties of any kind. OdoHUD is not liable for traffic citations, accidents, injuries, or data loss arising from use of the app or Web Portal. For questions, contact [support@example.com].',
          ),
        ],
      ),
    );
  }

  Widget _buildSection({
    required HudTheme theme,
    required String title,
    required String body,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              color: theme.textColor,
              fontSize: 14.5,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: TextStyle(
              color: theme.subtitleColor,
              fontSize: 13.5,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
