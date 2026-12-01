import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';
import '../../providers/theme_provider.dart';
import '../../services/native_hud_service.dart';
import '../../services/permission_service.dart';
import '../widgets/oem_guide_modal.dart';
import '../widgets/settings/settings_section_primitives.dart';

class PermissionsScreen extends ConsumerStatefulWidget {
  const PermissionsScreen({super.key});

  @override
  ConsumerState<PermissionsScreen> createState() => _PermissionsScreenState();
}

class _PermissionsScreenState extends ConsumerState<PermissionsScreen>
    with WidgetsBindingObserver {
  PermissionStatusReport? _permissionsReport;
  bool _overlayGranted = false;
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refreshPermissions();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _refreshPermissions();
    }
  }

  Future<void> _refreshPermissions() async {
    final results = await Future.wait([
      PermissionService.instance.checkCurrentStatus(),
      NativeHudService.instance.hasOverlayPermission(),
    ]);
    if (mounted) {
      setState(() {
        _permissionsReport = results[0] as PermissionStatusReport;
        _overlayGranted = results[1] as bool;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(hudThemeProvider);
    final report = _permissionsReport;
    final locGranted = report?.locationWhenInUse ?? false;
    final notifGranted = report?.notification ?? false;
    final batteryIgnored = report?.batteryOptimizationIgnored ?? false;
    final coreReady = locGranted && notifGranted && batteryIgnored;

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      appBar: AppBar(
        backgroundColor: theme.backgroundColor,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        title: Text(
          'Permissions',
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
        actions: [
          IconButton(
            icon: Icon(
              Icons.refresh_rounded,
              color: theme.subtitleColor,
              size: 20,
            ),
            tooltip: 'Refresh',
            onPressed: () {
              HapticFeedback.selectionClick();
              _refreshPermissions();
            },
          ),
        ],
      ),
      body: _isLoading
          ? Center(
              child: CircularProgressIndicator(color: theme.speedNormal),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
              children: [
                _buildStatusPill(coreReady, theme),
                const SizedBox(height: 20),
                SettingsSectionLabel(text: 'Access', theme: theme),
                SettingsGroupCard(
                  theme: theme,
                  children: [
                    _buildPermissionRow(
                      icon: Icons.gps_fixed_rounded,
                      title: 'GPS Location',
                      isGranted: locGranted,
                      grantedLabel: 'Granted',
                      actionLabel: 'Grant',
                      onTap: () async {
                        if (!locGranted) {
                          await PermissionService.instance
                              .requestLocationWhenInUse();
                        } else {
                          await PermissionService.instance
                              .openAppSettingsPage();
                        }
                        _refreshPermissions();
                      },
                      theme: theme,
                    ),
                    _buildPermissionRow(
                      icon: Icons.notifications_none_rounded,
                      title: 'Notifications',
                      isGranted: notifGranted,
                      grantedLabel: 'Allowed',
                      actionLabel: 'Enable',
                      onTap: () async {
                        if (!notifGranted) {
                          await PermissionService.instance
                              .requestNotification();
                          _refreshPermissions();
                        }
                      },
                      theme: theme,
                    ),
                    _buildPermissionRow(
                      icon: Icons.battery_saver_rounded,
                      title: 'Battery Whitelist',
                      isGranted: batteryIgnored,
                      grantedLabel: 'Unrestricted',
                      actionLabel: 'Allow',
                      onTap: () async {
                        await PermissionService.instance
                            .requestBatteryOptimizationExemption();
                        _refreshPermissions();
                      },
                      theme: theme,
                    ),
                    _buildPermissionRow(
                      icon: Icons.picture_in_picture_alt_rounded,
                      title: 'Floating HUD Overlay',
                      isGranted: _overlayGranted,
                      grantedLabel: 'Allowed',
                      actionLabel: 'Enable',
                      onTap: () async {
                        await NativeHudService.instance
                            .requestOverlayPermission();
                        _refreshPermissions();
                      },
                      theme: theme,
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                SettingsSectionLabel(text: 'Background Reliability', theme: theme),
                SettingsGroupCard(
                  theme: theme,
                  children: [
                    SettingsRow(
                      theme: theme,
                      icon: Icons.phonelink_setup_rounded,
                      title: 'OEM Autostart Guide',
                      subtitle: 'Xiaomi, Samsung, OnePlus & Huawei',
                      onTap: () => OemGuideModal.show(context),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  Widget _buildStatusPill(bool coreReady, HudTheme theme) {
    final color = coreReady ? theme.speedNormal : AppColors.warningAmber;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.all(color: color.withValues(alpha: 0.25), width: 0.8),
      ),
      child: Row(
        children: [
          Icon(
            coreReady
                ? Icons.check_circle_outline_rounded
                : Icons.info_outline_rounded,
            color: color,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              coreReady
                  ? 'All core tracking permissions active'
                  : 'Enable missing permissions for reliable background trips',
              style: TextStyle(
                color: theme.textColor.withValues(alpha: 0.9),
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionRow({
    required IconData icon,
    required String title,
    required bool isGranted,
    required String grantedLabel,
    required String actionLabel,
    required VoidCallback onTap,
    required HudTheme theme,
  }) {
    final statusColor =
        isGranted ? theme.speedNormal : AppColors.warningAmber;

    return SettingsRow(
      theme: theme,
      icon: icon,
      iconColor: statusColor,
      title: title,
      showChevron: false,
      onTap: onTap,
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: isGranted
              ? statusColor.withValues(alpha: 0.12)
              : statusColor.withValues(alpha: 0.18),
          borderRadius: BorderRadius.circular(6),
        ),
        child: Text(
          isGranted ? grantedLabel : actionLabel,
          style: TextStyle(
            color: statusColor,
            fontSize: 12,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}
