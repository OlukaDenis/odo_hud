import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/theme/hud_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/models/trip_record.dart';
import 'minimal_route_map_preview.dart';

/// Minimalistic, editorial trip card featuring a full-card-height vector route
/// mini-map on the left edge, the vehicle mode icon inline before the title,
/// compact date + duration metadata, and tabular primary distance.
class MinimalTripCard extends StatelessWidget {
  final TripRecord trip;
  final HudTheme theme;
  final bool isMetric;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

  const MinimalTripCard({
    super.key,
    required this.trip,
    required this.theme,
    required this.isMetric,
    required this.onTap,
    this.onDelete,
  });

  String _formatCompactDuration(int seconds) {
    if (seconds < 60) return '${seconds}s';
    final hours = seconds ~/ 3600;
    final minutes = (seconds % 3600) ~/ 60;
    if (hours > 0) return '${hours}h ${minutes}m';
    return '${minutes}m';
  }

  @override
  Widget build(BuildContext context) {
    final mode = trip.resolvedRideMode;
    final dist = isMetric
        ? trip.distanceKm
        : UnitConverter.kmToMiles(trip.distanceKm);
    final distUnit = isMetric ? 'km' : 'mi';
    final durationSec = trip.movingDurationSeconds > 0
        ? trip.movingDurationSeconds
        : trip.durationSeconds;
    final dateStr = DateFormat('EEE, MMM d').format(trip.startTime);
    final durationStr = _formatCompactDuration(durationSec);
    final routePoints = trip.routePoints;

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: theme.cardBackgroundColor,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          side: theme.cardBorderSide,
        ),
        child: InkWell(
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          onLongPress: onDelete,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Full-card-height vector route mini-map on the left
                MinimalRouteMapPreview(
                  routePoints: routePoints,
                  theme: theme,
                  width: 78,
                  strokeWidth: 2.0,
                  padding: 8.0,
                ),
                // Hairline separator between mini-map and content
                Container(
                  width: 0.7,
                  color: theme.textColor.withValues(
                    alpha: theme.isDarkMode ? 0.08 : 0.07,
                  ),
                ),

                // Right Content: Vehicle Icon + Title, Date · Duration, Distance + Chevron
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 13,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    mode.icon,
                                    size: 15,
                                    color: theme.subtitleColor
                                        .withValues(alpha: 0.9),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      trip.title.isEmpty
                                          ? 'Recorded Trip'
                                          : trip.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 14.5,
                                        fontWeight: FontWeight.w600,
                                        color: theme.textColor,
                                        letterSpacing: -0.1,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$dateStr  ·  $durationStr',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: theme.subtitleColor,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),

                        // Primary Distance + Subtle Chevron
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(
                              dist.toStringAsFixed(1),
                              style: theme
                                  .getTelemetryTextStyle(
                                    fontSize: 16,
                                    color: theme.textColor,
                                    fontWeight: FontWeight.w700,
                                  )
                                  .copyWith(
                                    fontFeatures: const [
                                      FontFeature.tabularFigures(),
                                    ],
                                  ),
                            ),
                            const SizedBox(width: 3),
                            Text(
                              distUnit,
                              style: TextStyle(
                                fontSize: 11,
                                color: theme.subtitleColor,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(width: 2),
                        Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: theme.subtitleColor.withValues(alpha: 0.55),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
