import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';

enum PermissionPriority {
  required,
  recommended,
  optional,
}

/// Shared copy for all system permissions so Onboarding and Settings stay consistent.
class PermissionCopy {
  PermissionCopy._();

  static const String locationTitle = 'GPS Location';
  static const String locationDescription =
      'Measures your live speed, trip distance, and route breadcrumbs. Choose "Allow all the time" so tracking continues accurately when your screen is off.';

  static const String notificationsTitle = 'Notifications';
  static const String notificationsDescription =
      'Shows a persistent live trip bar with speed, distance, and time—and keeps Android\'s background GPS service active during long rides.';

  static const String batteryTitle = 'Battery Whitelist';
  static const String batteryDescription =
      'Prevents Android battery saver from putting OdoHUD to sleep so background trip recording and distance tracking stay uninterrupted.';

  static const String overlayTitle = 'Floating HUD Overlay';
  static const String overlayDescription =
      'Displays a draggable mini speed pill over Google Maps or other navigation apps while a trip is recording.';
}

/// Polished, self-contained permission card displaying an icon badge, title,
/// importance badge, granted/action status pill, and a full untruncated
/// multi-line description explaining why OdoHUD needs the permission.
class PermissionCard extends StatelessWidget {
  final HudTheme theme;
  final IconData icon;
  final String title;
  final String description;
  final PermissionPriority priority;
  final bool isGranted;
  final String grantedLabel;
  final String actionLabel;
  final VoidCallback onTap;

  const PermissionCard({
    super.key,
    required this.theme,
    required this.icon,
    required this.title,
    required this.description,
    required this.priority,
    required this.isGranted,
    this.grantedLabel = 'Granted',
    this.actionLabel = 'Allow',
    required this.onTap,
  });

  String get _priorityLabel {
    switch (priority) {
      case PermissionPriority.required:
        return 'REQUIRED';
      case PermissionPriority.recommended:
        return 'RECOMMENDED';
      case PermissionPriority.optional:
        return 'OPTIONAL';
    }
  }

  Color _priorityColor(HudTheme theme) {
    switch (priority) {
      case PermissionPriority.required:
        return AppColors.warningAmber;
      case PermissionPriority.recommended:
        return theme.speedNormal;
      case PermissionPriority.optional:
        return theme.subtitleColor;
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusColor = isGranted
        ? theme.speedNormal
        : (priority == PermissionPriority.optional
            ? theme.subtitleColor
            : AppColors.warningAmber);
    final priorityColor = _priorityColor(theme);

    return Material(
      color: theme.cardBackgroundColor,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(HudTheme.cardRadius + 2),
        side: BorderSide(
          color: isGranted
              ? theme.speedNormal.withValues(alpha: 0.22)
              : theme.cardBorderColor,
          width: 0.9,
        ),
      ),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: statusColor.withValues(alpha: 0.13),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: statusColor.withValues(alpha: 0.24),
                        width: 0.7,
                      ),
                    ),
                    child: Icon(icon, color: statusColor, size: 19),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            color: theme.textColor,
                            fontSize: 14.5,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -0.1,
                          ),
                        ),
                        if (!isGranted) ...[
                          const SizedBox(height: 3),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: priorityColor.withValues(alpha: 0.13),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              _priorityLabel,
                              style: TextStyle(
                                color: priorityColor,
                                fontSize: 9.5,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.7,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  _buildStatusPill(statusColor),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                description,
                style: TextStyle(
                  color: theme.subtitleColor.withValues(alpha: 0.9),
                  fontSize: 12.5,
                  height: 1.45,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStatusPill(Color statusColor) {
    final pillColor = isGranted ? theme.speedNormal : AppColors.warningAmber;
    final actionBg = isGranted
        ? pillColor.withValues(alpha: 0.13)
        : (priority == PermissionPriority.optional
            ? theme.textColor.withValues(alpha: 0.08)
            : pillColor.withValues(alpha: 0.18));
    final actionFg = isGranted
        ? pillColor
        : (priority == PermissionPriority.optional
            ? theme.textColor.withValues(alpha: 0.85)
            : pillColor);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
      decoration: BoxDecoration(
        color: actionBg,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (isGranted) ...[
            Icon(Icons.check_rounded, size: 14, color: actionFg),
            const SizedBox(width: 4),
          ],
          Text(
            isGranted ? grantedLabel : actionLabel,
            style: TextStyle(
              color: actionFg,
              fontSize: 12,
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}
