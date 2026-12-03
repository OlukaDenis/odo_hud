import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';

/// Modal bottom sheet explaining why OdoHUD needs Notification permission
/// (persistent live trip bar + reliable background GPS service) with an
/// Allow CTA and Not Now dismissal.
class NotificationPermissionSheet extends StatefulWidget {
  final HudTheme theme;
  final Future<bool> Function() onAllow;

  const NotificationPermissionSheet({
    super.key,
    required this.theme,
    required this.onAllow,
  });

  static Future<bool> show(
    BuildContext context, {
    required HudTheme theme,
    required Future<bool> Function() onAllow,
  }) async {
    final result = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => NotificationPermissionSheet(
        theme: theme,
        onAllow: onAllow,
      ),
    );
    return result ?? false;
  }

  @override
  State<NotificationPermissionSheet> createState() =>
      _NotificationPermissionSheetState();
}

class _NotificationPermissionSheetState
    extends State<NotificationPermissionSheet> {
  bool _isRequesting = false;

  Future<void> _handleAllow() async {
    if (_isRequesting) return;
    HapticFeedback.selectionClick();
    setState(() => _isRequesting = true);
    bool granted = false;
    try {
      granted = await widget.onAllow();
    } finally {
      if (mounted) {
        Navigator.of(context).pop(granted);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;
    final accent = theme.speedNormal;
    final onAccent =
        accent.computeLuminance() > 0.5 ? Colors.black : Colors.white;

    return Container(
      padding: EdgeInsets.fromLTRB(
        20,
        14,
        20,
        24 + MediaQuery.paddingOf(context).bottom,
      ),
      decoration: BoxDecoration(
        color: theme.isDarkMode
            ? const Color(0xFF141820)
            : const Color(0xFFFFFFFF),
        borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
        border: Border.all(color: theme.cardBorderColor, width: 1),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Container(
            width: 40,
            height: 4,
            decoration: BoxDecoration(
              color: theme.isDarkMode ? Colors.white24 : Colors.black26,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 18),

          // Header
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.warningAmber.withValues(alpha: 0.14),
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: AppColors.warningAmber.withValues(alpha: 0.28),
                    width: 0.9,
                  ),
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: AppColors.warningAmber,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Enable Trip Notifications',
                      style: TextStyle(
                        fontSize: 18,
                        color: theme.textColor,
                        fontWeight: FontWeight.w700,
                        letterSpacing: -0.2,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Recommended for reliable background trips',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: theme.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),

          // Benefits container
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: theme.isDarkMode
                  ? const Color(0xFF1B202A)
                  : const Color(0xFFF2F3F7),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: theme.cardBorderColor),
            ),
            child: Column(
              children: [
                _buildBenefitRow(
                  icon: Icons.speed_rounded,
                  title: 'Live Trip Glance',
                  body:
                      'See real-time speed, distance, and duration right in your notification bar.',
                  theme: theme,
                ),
                const SizedBox(height: 12),
                _buildBenefitRow(
                  icon: Icons.gps_fixed_rounded,
                  title: 'Uninterrupted Background GPS',
                  body:
                      'Keeps Android\'s foreground tracking service alive when your screen is off or you switch apps.',
                  theme: theme,
                ),
                const SizedBox(height: 12),
                _buildBenefitRow(
                  icon: Icons.file_download_done_rounded,
                  title: 'Backup & Export Alerts',
                  body:
                      'Get notified as soon as CSV trip exports and imports complete.',
                  theme: theme,
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),

          // Primary CTA
          SizedBox(
            width: double.infinity,
            height: 48,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: accent,
                foregroundColor: onAccent,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                ),
              ),
              onPressed: _isRequesting ? null : _handleAllow,
              child: _isRequesting
                  ? SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: onAccent,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      'Allow Notifications',
                      style: TextStyle(
                        color: onAccent,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
            ),
          ),
          const SizedBox(height: 8),

          // Secondary dismiss
          SizedBox(
            width: double.infinity,
            height: 44,
            child: TextButton(
              onPressed: _isRequesting
                  ? null
                  : () {
                      HapticFeedback.selectionClick();
                      Navigator.of(context).pop(false);
                    },
              style: TextButton.styleFrom(
                foregroundColor: theme.subtitleColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                ),
              ),
              child: const Text(
                'Not Now',
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.w600),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBenefitRow({
    required IconData icon,
    required String title,
    required String body,
    required HudTheme theme,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 28,
          height: 28,
          margin: const EdgeInsets.only(top: 1),
          decoration: BoxDecoration(
            color: theme.speedNormal.withValues(alpha: 0.13),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 15, color: theme.speedNormal),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  color: theme.textColor,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                body,
                style: TextStyle(
                  color: theme.subtitleColor.withValues(alpha: 0.88),
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
