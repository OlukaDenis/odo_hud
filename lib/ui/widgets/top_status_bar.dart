import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';

/// Compact, responsive Top Toolbar housing GPS signal status and all HUD
/// quick actions (Compass, HUD Mirror, Orientation, Fullscreen, Trip History,
/// Speedometer Skin, and Settings) in a single overflow-safe row.
class TopStatusBar extends StatefulWidget {
  final bool isGpsLocked;
  final double gpsAccuracyMeters;
  final HudTheme theme;
  final VoidCallback? onOpenSettings;
  final VoidCallback? onOpenTripHistory;
  final VoidCallback? onOpenFullscreen;
  final VoidCallback? onOpenCompass;
  final bool isRecordingTrip;
  final bool isTripPaused;
  final int recordedTripSeconds;
  final double recordedTripDistanceKm;
  final int batteryPercent;
  final bool isLandscape;
  final bool isHudMirrored;
  final VoidCallback? onToggleHud;
  final VoidCallback? onToggleOrientation;
  final VoidCallback? onSelectSkin;
  final GlobalKey? historyButtonKey;
  final GlobalKey? settingsButtonKey;

  const TopStatusBar({
    super.key,
    required this.isGpsLocked,
    required this.gpsAccuracyMeters,
    required this.theme,
    this.onOpenSettings,
    this.onOpenTripHistory,
    this.onOpenFullscreen,
    this.onOpenCompass,
    this.isRecordingTrip = false,
    this.isTripPaused = false,
    this.recordedTripSeconds = 0,
    this.recordedTripDistanceKm = 0.0,
    this.batteryPercent = 100,
    this.isLandscape = false,
    this.isHudMirrored = false,
    this.onToggleHud,
    this.onToggleOrientation,
    this.onSelectSkin,
    this.historyButtonKey,
    this.settingsButtonKey,
  });

  @override
  State<TopStatusBar> createState() => _TopStatusBarState();
}

class _TopStatusBarState extends State<TopStatusBar>
    with SingleTickerProviderStateMixin {
  late AnimationController _pulseController;
  late Animation<double> _pulseAnimation;

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    )..repeat(reverse: true);
    _pulseAnimation = CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    );
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isNarrow = width < 380;
        final isCompact = width < 430;
        final double btnSize = isNarrow ? 32.0 : (isCompact ? 35.0 : 38.0);
        final double iconSize = isNarrow ? 17.0 : 19.0;
        final double gap = isNarrow ? 4.0 : 5.0;
        final double horizontalPadding = isNarrow ? 10.0 : 14.0;

        final List<Widget> actionButtons = [];

        void addButton({
          required IconData icon,
          required String tooltip,
          required VoidCallback onTap,
          bool isActive = false,
          GlobalKey? buttonKey,
        }) {
          if (actionButtons.isNotEmpty) {
            actionButtons.add(SizedBox(width: gap));
          }
          final button = _buildToolbarButton(
            icon: icon,
            tooltip: tooltip,
            onTap: onTap,
            size: btnSize,
            iconSize: iconSize,
            isActive: isActive,
          );
          actionButtons.add(
            buttonKey != null ? KeyedSubtree(key: buttonKey, child: button) : button,
          );
        }

        if (widget.onOpenCompass != null) {
          addButton(
            icon: Icons.explore_outlined,
            tooltip: 'Compass',
            onTap: widget.onOpenCompass!,
          );
        }
        if (widget.onToggleHud != null) {
          addButton(
            icon: Icons.flip_rounded,
            tooltip: 'Flip HUD',
            onTap: widget.onToggleHud!,
            isActive: widget.isHudMirrored,
          );
        }
        if (widget.onToggleOrientation != null) {
          addButton(
            icon: widget.isLandscape
                ? Icons.stay_current_portrait_rounded
                : Icons.stay_current_landscape_rounded,
            tooltip: widget.isLandscape ? 'Portrait Mode' : 'Landscape Mode',
            onTap: widget.onToggleOrientation!,
          );
        }
        if (widget.onOpenFullscreen != null) {
          addButton(
            icon: Icons.fullscreen_rounded,
            tooltip: 'Fullscreen HUD',
            onTap: widget.onOpenFullscreen!,
          );
        }
        if (widget.onOpenTripHistory != null) {
          addButton(
            icon: Icons.history_rounded,
            tooltip: 'Trip Summary',
            onTap: widget.onOpenTripHistory!,
            buttonKey: widget.historyButtonKey,
          );
        }
        if (widget.onSelectSkin != null) {
          addButton(
            icon: Icons.speed_rounded,
            tooltip: 'Speedometer Skin',
            onTap: widget.onSelectSkin!,
          );
        }
        if (widget.onOpenSettings != null) {
          addButton(
            icon: Icons.settings,
            tooltip: 'Settings',
            onTap: widget.onOpenSettings!,
            buttonKey: widget.settingsButtonKey,
          );
        }

        return Container(
          padding: EdgeInsets.symmetric(
            horizontal: horizontalPadding,
            vertical: 6,
          ),
          decoration: BoxDecoration(
            color: widget.theme.backgroundColor,
            border: Border(
              bottom: BorderSide(
                color: widget.theme.smoothCardBorderColor,
                width: 0.8,
              ),
            ),
          ),
          child: Row(
            children: [
              // Left: Compact GPS Status Pill
              _buildGpsPill(
                height: btnSize,
                showLabel: !isNarrow,
              ),
              SizedBox(width: gap + 2),

              // Right: All HUD & Navigation Icons (overflow-safe on narrow devices)
              Expanded(
                child: Align(
                  alignment: Alignment.centerRight,
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    physics: const BouncingScrollPhysics(),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: actionButtons,
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildGpsPill({required double height, required bool showLabel}) {
    final locked = widget.isGpsLocked;
    final isTracking = widget.isRecordingTrip;
    final pillColor = locked
        ? AppColors.gpsLocked
        : (isTracking ? AppColors.gpsSearching : widget.theme.subtitleColor);
    final accuracy = widget.gpsAccuracyMeters;

    final int activeBars;
    if (!locked) {
      activeBars = isTracking ? 1 : 0;
    } else if (accuracy <= 6) {
      activeBars = 4;
    } else if (accuracy <= 14) {
      activeBars = 3;
    } else if (accuracy <= 25) {
      activeBars = 2;
    } else {
      activeBars = 1;
    }

    final tooltipMsg = locked
        ? 'GPS Connected: ±${accuracy.toStringAsFixed(0)}m accuracy'
        : (isTracking
            ? 'Acquiring GPS Signal...'
            : 'GPS Idle — Tap Start to track');

    return Tooltip(
      message: tooltipMsg,
      child: Container(
        height: height,
        padding: EdgeInsets.symmetric(horizontal: showLabel ? 8 : 7),
        decoration: BoxDecoration(
          color: widget.theme.cardBackgroundColor,
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          border: Border.fromBorderSide(widget.theme.cardBorderSide),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            _buildSignalBars(
              activeBars: activeBars,
              color: pillColor,
              isSearching: isTracking && !locked,
            ),
            if (showLabel) ...[
              const SizedBox(width: 6),
              Text(
                'GPS',
                style: widget.theme.getTelemetryTextStyle(
                  fontSize: 11,
                  color: locked ? widget.theme.textColor : pillColor,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSignalBars({
    required int activeBars,
    required Color color,
    required bool isSearching,
  }) {
    const barHeights = [4.0, 6.5, 9.0, 11.5];
    const barWidth = 2.5;

    return AnimatedBuilder(
      animation: _pulseAnimation,
      builder: (context, child) {
        final searchingAlpha = 0.3 + (_pulseAnimation.value * 0.7);

        return SizedBox(
          height: 12,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(4, (index) {
              final isActive = index < activeBars;
              final barColor = isSearching
                  ? color.withValues(alpha: searchingAlpha)
                  : (isActive ? color : color.withValues(alpha: 0.20));

              return Container(
                margin: EdgeInsets.only(right: index < 3 ? 2.0 : 0),
                width: barWidth,
                height: barHeights[index],
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(1),
                ),
              );
            }),
          ),
        );
      },
    );
  }

  Widget _buildToolbarButton({
    required IconData icon,
    required String tooltip,
    required VoidCallback onTap,
    required double size,
    required double iconSize,
    bool isActive = false,
  }) {
    final activeBg = widget.theme.speedNormal;
    final activeFg =
        ThemeData.estimateBrightnessForColor(activeBg) == Brightness.dark
            ? Colors.white
            : Colors.black;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: isActive ? activeBg : widget.theme.cardBackgroundColor,
            borderRadius: BorderRadius.circular(HudTheme.cardRadius),
            border: isActive
                ? Border.all(color: activeBg, width: 0.8)
                : Border.fromBorderSide(widget.theme.cardBorderSide),
          ),
          child: Tooltip(
            message: tooltip,
            child: Icon(
              icon,
              size: iconSize,
              color: isActive
                  ? activeFg
                  : widget.theme.textColor.withValues(alpha: 0.92),
            ),
          ),
        ),
      ),
    );
  }
}

/// Alias for TopToolbar
typedef TopToolbar = TopStatusBar;
