import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';

/// Enlarged Ergonomic Bottom Action Bar.
/// Exclusively houses the trip control actions:
/// 1. Start / Stop Trip Recording
/// 2. Pause / Resume Recording
/// 3. Guarded Hold-to-Reset Trip
class ActionBar extends StatelessWidget {
  final bool isRecordingTrip;
  final VoidCallback onToggleRecording;
  final bool isTripPaused;
  final VoidCallback? onTogglePause;
  final VoidCallback onResetTrip;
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
    required this.onResetTrip,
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
                    // 1. Pause / Resume Button (shown only while trip is active)
                    SizedBox(
                      width: 52,
                      height: 48,
                      child: _buildPauseResumeButton(),
                    ),
                    const SizedBox(width: 12),

                    // 2. Stop Button
                    Expanded(child: _buildStartStopButton()),
                    const SizedBox(width: 12),

                    // 3. Reset / Discard Button (shown only while trip is active)
                    SizedBox(
                      width: 52,
                      height: 48,
                      child: _ResetButton(
                        onReset: onResetTrip,
                        theme: theme,
                        isRecordingTrip: isRecordingTrip,
                      ),
                    ),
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

    Color bg;
    Color border;
    Color fg;
    IconData icon;
    String tooltip;

    final isDark = theme.isDarkMode;
    if (!canPause) {
      bg = isDark ? theme.cardBackgroundColor : const Color(0xFFE8E8ED);
      border = theme.cardBorderColor.withValues(alpha: 0.4);
      fg = isDark ? Colors.white24 : Colors.black26;
      icon = Icons.pause_rounded;
      tooltip = 'Pause Recording';
    } else if (isPaused) {
      bg = isDark ? const Color(0xFF10261A) : const Color(0xFFE8F5E9);
      border = const Color(0xFF34D399);
      fg = isDark ? const Color(0xFF34D399) : const Color(0xFF00897B);
      icon = Icons.play_arrow_rounded;
      tooltip = 'Resume Recording';
    } else {
      bg = isDark ? const Color(0xFF281C09) : const Color(0xFFFFF3E0);
      border = const Color(0xFFFFB340);
      fg = isDark ? const Color(0xFFFFB340) : const Color(0xFFE65100);
      icon = Icons.pause_rounded;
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
            child: Center(child: Icon(icon, size: 22, color: fg)),
          ),
        ),
      ),
    );
  }
}

class _ResetButton extends StatelessWidget {
  final VoidCallback onReset;
  final HudTheme theme;
  final bool isRecordingTrip;

  const _ResetButton({
    required this.onReset,
    required this.theme,
    required this.isRecordingTrip,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = theme.isDarkMode;
    final bg = isDark ? theme.cardBackgroundColor : const Color(0xFFE8E8ED);
    final border = isRecordingTrip
        ? AppColors.criticalRed.withValues(alpha: 0.6)
        : theme.cardBorderColor;
    final fg = isRecordingTrip
        ? AppColors.criticalRed
        : theme.textColor.withValues(alpha: 0.85);

    return Material(
      color: Colors.transparent,
      child: Tooltip(
        message: isRecordingTrip
            ? 'Discard Trip & Reset'
            : 'Reset Trip Counters',
        child: InkWell(
          onTap: () {
            HapticFeedback.mediumImpact();
            onReset();
          },
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          child: Ink(
            height: 48,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              border: Border.all(
                color: border.withValues(alpha: 0.45),
                width: 0.8,
              ),
            ),
            child: Center(
              child: Icon(Icons.refresh_rounded, size: 22, color: fg),
            ),
          ),
        ),
      ),
    );
  }
}
