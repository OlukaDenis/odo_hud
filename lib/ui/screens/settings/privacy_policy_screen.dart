import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/theme/hud_theme.dart';
import '../../../providers/theme_provider.dart';

class PrivacyPolicyScreen extends ConsumerWidget {
  const PrivacyPolicyScreen({super.key});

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
          'Privacy Policy',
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
            title: '100% On-Device Storage',
            body:
                'OdoHUD is an offline-first application. Your lifetime odometer, recorded trips, GPS route paths, and preferences are stored locally on your device. OdoHUD does not require an account and never uploads your trips to our servers.',
          ),
          const SizedBox(height: 12),
          _buildSection(
            theme: theme,
            title: 'Location & Motion Sensors',
            body:
                'GPS location and device compass data are used solely to calculate real-time speed, heading, distance, and route breadcrumbs during active trips. Location tracking stops automatically when you finish or discard a trip.',
          ),
          const SizedBox(height: 12),
          _buildSection(
            theme: theme,
            title: 'Map Tiles & Address Lookup',
            body:
                'When you open the Map skin or view a recorded route, map tiles are loaded via Google Maps. When a trip starts, pauses, or ends, OdoHUD uses your device\'s built-in geocoder to resolve a human-readable street address for your local trip timeline.',
          ),
          const SizedBox(height: 12),
          _buildSection(
            theme: theme,
            title: 'Your Data & CSV Backups',
            body:
                'Exported CSV files are saved locally to your device\'s Downloads/OdoHUD folder only when you explicitly request an export. You can delete individual trips or clear all trip history at any time from the All Trips screen.',
          ),
          const SizedBox(height: 12),
          _buildSection(
            theme: theme,
            title: 'Optional Web Portal & Private Sync',
            body:
                'If you link your phone to the OdoHUD Web Portal by scanning a QR code, your trips and live ride stats are end-to-end encrypted so only your phone and linked browser can read them. Linked browsers automatically sign out if OdoHUD is not opened for 14 days, and you can unlink any browser at any time.',
          ),
          const SizedBox(height: 12),
          _buildSection(
            theme: theme,
            title: 'No Ads or Third-Party Tracking',
            body:
                'OdoHUD contains no advertising SDKs, no behavioral analytics, and does not sell or share your location or trip history with third parties.',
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
