import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_constants.dart';
import '../../../core/theme/hud_theme.dart';
import '../../../providers/sync_provider.dart';
import '../../../providers/theme_provider.dart';
import '../../../services/sync/sync_orchestrator.dart';
import '../../widgets/settings/settings_section_primitives.dart';
import 'qr_pairing_scanner_screen.dart';

class LinkedDevicesScreen extends ConsumerWidget {
  const LinkedDevicesScreen({super.key});

  void _openScanner(BuildContext context) {
    HapticFeedback.selectionClick();
    try {
      context.push('/settings/linked-devices/scan');
    } catch (_) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const QrPairingScannerScreen()),
      );
    }
  }

  void _editGatewayUrl(BuildContext context, WidgetRef ref, HudTheme theme, String current) {
    final controller = TextEditingController(text: current);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: theme.isDarkMode ? const Color(0xFF16181E) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          side: theme.cardBorderSide,
        ),
        title: Text(
          'Sync Gateway URL',
          style: TextStyle(color: theme.textColor, fontSize: 16, fontWeight: FontWeight.bold),
        ),
        content: TextField(
          controller: controller,
          style: TextStyle(color: theme.textColor, fontSize: 13.5),
          decoration: InputDecoration(
            hintText: 'http://192.168.1.10:8080',
            hintStyle: TextStyle(color: theme.subtitleColor),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: TextStyle(color: theme.subtitleColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.speedNormal,
              foregroundColor: Colors.black,
            ),
            onPressed: () async {
              final url = controller.text.trim();
              if (url.isNotEmpty) {
                await ref.read(syncProvider.notifier).updateGatewayUrl(url);
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = ref.watch(hudThemeProvider);
    final syncState = ref.watch(syncProvider);
    final companions = syncState.companions;
    final canLinkMore = companions.length < AppConstants.maxLinkedCompanions;

    final statusColor = switch (syncState.connectionState) {
      SyncConnectionState.connected => AppColors.gpsLocked,
      SyncConnectionState.connecting => AppColors.warningAmber,
      SyncConnectionState.disconnected => theme.subtitleColor,
    };
    final statusLabel = switch (syncState.connectionState) {
      SyncConnectionState.connected => 'Encrypted Sync Active',
      SyncConnectionState.connecting => 'Connecting to Web Portal...',
      SyncConnectionState.disconnected =>
        companions.isEmpty ? 'No Browsers Linked' : 'Standby / Offline',
    };

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        backgroundColor: theme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded, color: theme.textColor, size: 19),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          'Linked Web Portals',
          style: theme.getTelemetryTextStyle(
            fontSize: 18,
            color: theme.textColor,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: RefreshIndicator(
        color: AppColors.electricGreen,
        onRefresh: () => ref.read(syncProvider.notifier).refreshCompanions(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: [
          // Hero Link Card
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
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(color: statusColor, shape: BoxShape.circle),
                    ),
                    const SizedBox(width: 8),
                    Text(
                      statusLabel,
                      style: TextStyle(
                        color: theme.textColor,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  'Mirror your trips, live rides, and detailed analytics to OdoHUD Web with private end-to-end encryption. Linked browsers automatically sign out if OdoHUD is not opened for 14 days.',
                  style: TextStyle(color: theme.subtitleColor, fontSize: 12.5, height: 1.45),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.electricGreen,
                      foregroundColor: Colors.black,
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                      ),
                    ),
                    onPressed: canLinkMore ? () => _openScanner(context) : null,
                    icon: const Icon(Icons.qr_code_scanner_rounded, size: 20),
                    label: Text(
                      canLinkMore
                          ? 'Link a Web Portal (${companions.length}/${AppConstants.maxLinkedCompanions})'
                          : 'Max ${AppConstants.maxLinkedCompanions} Browsers Linked',
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 22),
          SettingsSectionLabel(
            text: 'Active Browsers (${companions.length}/${AppConstants.maxLinkedCompanions})',
            theme: theme,
          ),

          if (companions.isEmpty)
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor,
                borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                border: Border.fromBorderSide(theme.cardBorderSide),
              ),
              child: Text(
                'No companion browsers linked yet. Open the OdoHUD Web Portal on your computer and scan the QR code above.',
                style: TextStyle(color: theme.subtitleColor, fontSize: 13),
              ),
            )
          else ...[
            SettingsGroupCard(
              theme: theme,
              children: companions.map((c) {
                final linkedStr = DateFormat('MMM d, h:mm a')
                    .format(DateTime.fromMillisecondsSinceEpoch(c.linkedAtMs));
                return ListTile(
                  leading: Icon(Icons.laptop_mac_rounded, color: theme.textColor),
                  title: Text(
                    c.deviceName,
                    style: TextStyle(
                      color: theme.textColor,
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    'Linked $linkedStr',
                    style: TextStyle(color: theme.subtitleColor, fontSize: 12),
                  ),
                  trailing: IconButton(
                    tooltip: 'Revoke browser',
                    icon: const Icon(Icons.logout_rounded, color: AppColors.criticalRed, size: 20),
                    onPressed: () async {
                      HapticFeedback.mediumImpact();
                      await ref.read(syncProvider.notifier).revokeCompanion(c.companionDeviceId);
                    },
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            TextButton.icon(
              onPressed: () async {
                HapticFeedback.heavyImpact();
                await ref.read(syncProvider.notifier).revokeAllCompanions();
              },
              icon: const Icon(Icons.delete_sweep_outlined, color: AppColors.criticalRed, size: 18),
              label: const Text(
                'Log Out All Linked Browsers',
                style: TextStyle(color: AppColors.criticalRed, fontWeight: FontWeight.w600),
              ),
            ),
          ],

          const SizedBox(height: 22),
          SettingsSectionLabel(text: 'Gateway Configuration', theme: theme),
          SettingsGroupCard(
            theme: theme,
            children: [
              SettingsRow(
                theme: theme,
                icon: Icons.dns_outlined,
                title: 'Gateway Server',
                valueText: syncState.gatewayUrl,
                onTap: () => _editGatewayUrl(context, ref, theme, syncState.gatewayUrl),
              ),
            ],
          ),
        ],
        ),
      ),
    );
  }
}
