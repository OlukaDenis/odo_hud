import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/theme/hud_theme.dart';
import '../../models/ride_mode.dart';
import '../../providers/ride_mode_provider.dart';
import '../../providers/telemetry_provider.dart';

/// Compact floating Car / Motorbike segmented switch overlaid at the bottom
/// of the speedometer / map skin area (both normal and fullscreen HUD).
///
/// Automatically locks to the active mode while a trip is recording so the
/// vehicle mode cannot be changed mid-ride.
class RideModeSwitch extends ConsumerWidget {
  final HudTheme theme;
  final bool? isLockedOverride;

  const RideModeSwitch({
    super.key,
    required this.theme,
    this.isLockedOverride,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeMode = ref.watch(rideModeProvider).activeMode;
    final notifier = ref.read(rideModeProvider.notifier);
    final bool isLocked = isLockedOverride ??
        ref.watch(telemetryProvider).isRecordingTrip;

    final bg = (theme.isDarkMode ? const Color(0xFF101319) : Colors.white)
        .withValues(alpha: 0.90);
    final activeFg =
        ThemeData.estimateBrightnessForColor(theme.speedNormal) ==
                Brightness.dark
            ? Colors.white
            : Colors.black;

    return Tooltip(
      message: isLocked
          ? '${activeMode.label} mode locked during active trip'
          : 'Switch between Car and Motorbike mode',
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          border: Border.fromBorderSide(theme.cardBorderSide),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.22),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: RideMode.values.map((mode) {
            final isSelected = activeMode == mode;
            final inactiveColor = isLocked
                ? theme.subtitleColor.withValues(alpha: 0.35)
                : theme.subtitleColor;

            return GestureDetector(
              onTap: isLocked
                  ? null
                  : () {
                      if (!isSelected) {
                        HapticFeedback.selectionClick();
                        notifier.setActiveMode(mode);
                      }
                    },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected ? theme.speedNormal : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      mode.icon,
                      size: 15,
                      color: isSelected ? activeFg : inactiveColor,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      mode.shortLabel,
                      style: theme.getTelemetryTextStyle(
                        fontSize: 11,
                        color: isSelected ? activeFg : inactiveColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (isLocked && isSelected) ...[
                      const SizedBox(width: 4),
                      Icon(
                        Icons.lock_outline_rounded,
                        size: 11,
                        color: activeFg.withValues(alpha: 0.8),
                      ),
                    ],
                  ],
                ),
              ),
            );
          }).toList(),
        ),
      ),
    );
  }
}
