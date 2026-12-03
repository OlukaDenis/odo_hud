import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/theme/hud_theme.dart';

/// Enlarged Ergonomic Bottom Action Bar.
/// Exclusively houses the trip control actions:
/// - Idle: Full-width `Start` button
/// - Active trip: Balanced 50/50 split of `Pause` / `Resume` and `Stop`
class ActionBar extends StatelessWidget {
  final bool isRecordingTrip;
  final VoidCallback onToggleRecording;
  final bool isTripPaused;
  final VoidCallback? onTogglePause;
  final HudTheme theme;

  // Retained as optional for backwards compatibility
  final bool isHudMirrored;
  final VoidCallback? onToggleHud;
  final bool isLandscape;
  final VoidCallback? onToggleOrientation;
  final VoidCallback? onOpenSettings;

  const ActionBar({
    super.key,
    required this.isRecordingTrip,
    required this.onToggleRecording,
    this.isTripPaused = false,
    this.onTogglePause,
    required this.theme,
    this.isHudMirrored = false,
    this.onToggleHud,
    this.isLandscape = false,
    this.onToggleOrientation,
    this.onOpenSettings,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      decoration: BoxDecoration(
        color: theme.backgroundColor,
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 48,
          child: isRecordingTrip
              ? Row(
                  children: [
                    // 1. Pause / Resume Button (50% width while recording)
                    Expanded(child: _buildPauseResumeButton()),
                    const SizedBox(width: 12),

                    // 2. Stop Button (50% width while recording)
                    Expanded(child: _buildStartStopButton()),
                  ],
                )
              : Row(
                  children: [
                    // Only Start Button is displayed before a trip begins
                    Expanded(child: _buildStartStopButton()),
                  ],
                ),
        ),
      ),
    );
  }

  Widget _buildStartStopButton() {
    final active = isRecordingTrip;
    final solidBg = active ? const Color(0xFFFF3B30) : theme.speedNormal;
    final solidFg = active
        ? Colors.white
        : (ThemeData.estimateBrightnessForColor(solidBg) == Brightness.dark
              ? Colors.white
              : Colors.black);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.mediumImpact();
          onToggleRecording();
        },
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        child: Ink(
          decoration: BoxDecoration(
            color: solidBg,
            borderRadius: BorderRadius.circular(HudTheme.cardRadius),
            boxShadow: [
              BoxShadow(
                color: solidBg.withValues(alpha: 0.35),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      active ? Icons.stop_rounded : Icons.play_arrow_rounded,
                      size: 22,
                      color: solidFg,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      active ? 'Stop' : 'Start',
                      style: theme.getTelemetryTextStyle(
                        fontSize: 15,
                        color: solidFg,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPauseResumeButton() {
    final canPause = isRecordingTrip;
    final isPaused = isTripPaused;
    final isDark = theme.isDarkMode;

    final Color bg;
    final Color border;
    final Color fg;
    final IconData icon;
    final String label;
    final String tooltip;

    if (!canPause) {
      bg = isDark ? theme.cardBackgroundColor : const Color(0xFFE8E8ED);
      border = theme.cardBorderColor.withValues(alpha: 0.4);
      fg = isDark ? Colors.white24 : Colors.black26;
      icon = Icons.pause_rounded;
      label = 'Pause';
      tooltip = 'Pause Recording';
    } else if (isPaused) {
      bg = isDark ? const Color(0xFF10261A) : const Color(0xFFE8F5E9);
      border = const Color(0xFF34D399);
      fg = isDark ? const Color(0xFF34D399) : const Color(0xFF00897B);
      icon = Icons.play_arrow_rounded;
      label = 'Resume';
      tooltip = 'Resume Recording';
    } else {
      bg = isDark ? const Color(0xFF281C09) : const Color(0xFFFFF3E0);
      border = const Color(0xFFFFB340);
      fg = isDark ? const Color(0xFFFFB340) : const Color(0xFFE65100);
      icon = Icons.pause_rounded;
      label = 'Pause';
      tooltip = 'Pause Recording';
    }

    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: tooltip,
        child: InkWell(
          onTap: canPause
              ? () {
                  HapticFeedback.mediumImpact();
                  onTogglePause?.call();
                }
              : null,
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          child: Ink(
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              border: Border.all(
                color: border.withValues(alpha: 0.55),
                width: 0.9,
              ),
            ),
            child: Center(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(icon, size: 22, color: fg),
                      const SizedBox(width: 6),
                      Text(
                        label,
                        style: theme.getTelemetryTextStyle(
                          fontSize: 15,
                          color: fg,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
