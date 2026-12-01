import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../../core/theme/hud_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/models/trip_record.dart';

/// Minimalistic, uncluttered trip card displaying only the essentials:
/// Ride Mode icon (Car / Motorbike), title, date + compact duration,
/// and primary distance. Full stats & route map open in TripDetailScreen.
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

    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        child: InkWell(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          onTap: () {
            HapticFeedback.selectionClick();
            onTap();
          },
          onLongPress: onDelete,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              border: Border.fromBorderSide(theme.cardBorderSide),
            ),
            child: Row(
              children: [
                // Ride Mode Icon Badge (Car / Motorbike)
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: theme.isDarkMode
                        ? Colors.white.withValues(alpha: 0.06)
                        : Colors.black.withValues(alpha: 0.045),
                    borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  ),
                  child: Icon(
                    mode.icon,
                    size: 19,
                    color: theme.textColor.withValues(alpha: 0.85),
                  ),
                ),
                const SizedBox(width: 12),

                // Title & Date · Duration
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trip.title.isEmpty ? 'Recorded Ride' : trip.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w600,
                          color: theme.textColor,
                          letterSpacing: -0.1,
                        ),
                      ),
                      const SizedBox(height: 3),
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
                const SizedBox(width: 10),

                // Primary Distance + Subtle Chevron
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      dist.toStringAsFixed(1),
                      style: theme.getTelemetryTextStyle(
                        fontSize: 16,
                        color: theme.textColor,
                        fontWeight: FontWeight.w700,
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
                const SizedBox(width: 4),
                Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: theme.subtitleColor.withValues(alpha: 0.6),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
