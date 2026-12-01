import 'package:flutter/material.dart';

import '../../core/theme/hud_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../models/telemetry_state.dart';

/// Compact single-row 3-metric HUD telemetry strip showing
/// **Distance | Time | Max Speed** separated by faint hairline dividers
/// (stacks vertically with horizontal dividers in Landscape mode).
class AuxiliaryGrid extends StatelessWidget {
  final TelemetryState telemetry;
  final HudTheme theme;
  final bool isMetric;
  final bool isHudMirrored;
  final VoidCallback? onToggleHud;
  final bool isLandscape;
  final VoidCallback? onToggleOrientation;

  const AuxiliaryGrid({
    super.key,
    required this.telemetry,
    required this.theme,
    required this.isMetric,
    this.isHudMirrored = false,
    this.onToggleHud,
    this.isLandscape = false,
    this.onToggleOrientation,
  });

  @override
  Widget build(BuildContext context) {
    final String tripDist;
    final String tripDistUnit;
    if (theme.distanceUnit == 'm') {
      tripDist = (telemetry.tripDistanceKm * 1000).toStringAsFixed(0);
      tripDistUnit = 'm';
    } else {
      tripDist = isMetric
          ? telemetry.tripDistanceKm.toStringAsFixed(1)
          : telemetry.tripDistanceMiles.toStringAsFixed(1);
      tripDistUnit = isMetric ? 'km' : 'mi';
    }

    final maxSpeed = isMetric
        ? telemetry.maxSpeedKmh.toStringAsFixed(0)
        : UnitConverter.kmhToMph(telemetry.maxSpeedKmh).toStringAsFixed(0);
    final speedUnit = isMetric ? 'km/h' : 'mph';

    final movingTime = UnitConverter.formatMovingTime(
      telemetry.movingTimeSeconds,
    );

    final dividerColor = theme.textColor.withValues(
      alpha: theme.isDarkMode ? 0.1 : 0.08,
    );

    return Padding(
      padding: EdgeInsets.fromLTRB(14, 4, 14, isLandscape ? 8 : 6),
      child: Container(
        padding: EdgeInsets.symmetric(
          horizontal: isLandscape ? 12 : 8,
          vertical: isLandscape ? 10 : 12,
        ),
        decoration: BoxDecoration(
          color: theme.cardBackgroundColor,
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          border: Border.fromBorderSide(theme.cardBorderSide),
        ),
        child: isLandscape
            ? Column(
                mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                children: [
                  _buildMetricItem(
                    label: 'Distance',
                    value: tripDist,
                    unit: tripDistUnit,
                  ),
                  Divider(height: 12, thickness: 0.7, color: dividerColor),
                  _buildMetricItem(
                    label: 'Time',
                    value: movingTime,
                    unit: '',
                  ),
                  Divider(height: 12, thickness: 0.7, color: dividerColor),
                  _buildMetricItem(
                    label: 'Max Speed',
                    value: maxSpeed,
                    unit: speedUnit,
                  ),
                ],
              )
            : IntrinsicHeight(
                child: Row(
                  children: [
                    Expanded(
                      child: _buildMetricItem(
                        label: 'Distance',
                        value: tripDist,
                        unit: tripDistUnit,
                      ),
                    ),
                    Container(
                      width: 0.7,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: dividerColor,
                    ),
                    Expanded(
                      child: _buildMetricItem(
                        label: 'Time',
                        value: movingTime,
                        unit: '',
                      ),
                    ),
                    Container(
                      width: 0.7,
                      margin: const EdgeInsets.symmetric(vertical: 4),
                      color: dividerColor,
                    ),
                    Expanded(
                      child: _buildMetricItem(
                        label: 'Max Speed',
                        value: maxSpeed,
                        unit: speedUnit,
                      ),
                    ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _buildMetricItem({
    required String label,
    required String value,
    required String unit,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        Text(
          label.toUpperCase(),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: theme.subtitleColor.withValues(alpha: 0.78),
            fontSize: 10,
            fontWeight: FontWeight.w600,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: theme
                    .getTelemetryTextStyle(
                      fontSize: 18,
                      color: theme.textColor,
                      fontWeight: FontWeight.w700,
                    )
                    .copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 3),
                Text(
                  unit,
                  style: TextStyle(
                    color: theme.subtitleColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
