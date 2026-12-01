import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/hud_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/database/isar_service.dart';
import '../../data/models/trip_record.dart';
import '../../models/ride_mode.dart';
import '../../providers/theme_provider.dart';
import '../widgets/minimal_trip_card.dart';
import '../widgets/trip_summary_charts.dart';
import 'all_trips_screen.dart';
import 'trip_detail_screen.dart';

/// Ride Summary Dashboard (`/history`):
/// Displays All / Car / Motorbike filtering, lifetime KPIs, Distance & Speed
/// telemetry charts, and the 5 most recent rides with a "View All" archive link.
class TripHistoryScreen extends ConsumerStatefulWidget {
  final Stream<List<TripRecord>>? tripsStream;

  const TripHistoryScreen({super.key, this.tripsStream});

  @override
  ConsumerState<TripHistoryScreen> createState() => _TripHistoryScreenState();
}

class _TripHistoryScreenState extends ConsumerState<TripHistoryScreen> {
  final IsarService _isarService = IsarService.instance;
  RideMode? _filterMode; // null = All

  Stream<List<TripRecord>> get _effectiveStream =>
      widget.tripsStream ?? _isarService.watchAllTrips();

  void _openTripDetail(BuildContext context, TripRecord trip) {
    try {
      context.push('/history/detail', extra: trip);
    } catch (_) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => TripDetailScreen(trip: trip)),
      );
    }
  }

  void _openAllTrips(BuildContext context) {
    HapticFeedback.selectionClick();
    try {
      context.push('/history/all');
    } catch (_) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => AllTripsScreen(tripsStream: widget.tripsStream),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(hudThemeProvider);
    final isMetric = theme.isMetric;

    return StreamBuilder<List<TripRecord>>(
      stream: _effectiveStream,
      builder: (context, snapshot) {
        final allTrips = snapshot.data ?? [];
        final isLoading = snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData;

        final filteredTrips = _filterMode == null
            ? allTrips
            : allTrips
                .where((t) => t.resolvedRideMode == _filterMode)
                .toList();

        final recentTrips = filteredTrips.take(5).toList();

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: AppBar(
            backgroundColor: theme.backgroundColor,
            elevation: 0,
            scrolledUnderElevation: 0,
            centerTitle: false,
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
            title: Text(
              'Ride Summary',
              style: theme.getTelemetryTextStyle(
                fontSize: 19,
                color: theme.textColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            actions: [
              if (allTrips.isNotEmpty)
                TextButton(
                  onPressed: () => _openAllTrips(context),
                  child: Text(
                    'All (${allTrips.length})',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: theme.subtitleColor,
                    ),
                  ),
                ),
              const SizedBox(width: 6),
            ],
          ),
          body: isLoading
              ? Center(
                  child: CircularProgressIndicator(color: theme.speedNormal),
                )
              : allTrips.isEmpty
                  ? _buildEmptyState(context, theme)
                  : ListView(
                      padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
                      children: [
                        // 1. All / Car / Motorbike Segmented Filter
                        _buildModeFilterBar(theme),
                        const SizedBox(height: 16),

                        // 2. Summary KPI Grid
                        _buildSummaryKpis(filteredTrips, isMetric, theme),
                        const SizedBox(height: 14),

                        // 3. Telemetry Charts
                        if (filteredTrips.isNotEmpty) ...[
                          DistanceBarChartCard(
                            trips: filteredTrips,
                            theme: theme,
                            isMetric: isMetric,
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (filteredTrips.length >= 2) ...[
                          SpeedTrendChartCard(
                            trips: filteredTrips,
                            theme: theme,
                            isMetric: isMetric,
                          ),
                          const SizedBox(height: 18),
                        ] else ...[
                          const SizedBox(height: 10),
                        ],

                        // 4. Recent 5 Rides Header + View All Action
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              'Recent Rides',
                              style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: theme.textColor,
                              ),
                            ),
                            TextButton(
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 4,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              onPressed: () => _openAllTrips(context),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    'View All',
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w600,
                                      color: theme.subtitleColor,
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    Icons.chevron_right_rounded,
                                    size: 16,
                                    color: theme.subtitleColor,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),

                        // 5. Recent 5 Minimalistic Ride Cards
                        if (recentTrips.isEmpty)
                          Container(
                            padding: const EdgeInsets.all(20),
                            decoration: BoxDecoration(
                              color: theme.cardBackgroundColor,
                              borderRadius:
                                  BorderRadius.circular(HudTheme.cardRadius),
                              border: Border.fromBorderSide(
                                theme.cardBorderSide,
                              ),
                            ),
                            child: Center(
                              child: Text(
                                'No ${_filterMode?.label.toLowerCase() ?? ''} rides recorded yet.',
                                style: TextStyle(
                                  fontSize: 13,
                                  color: theme.subtitleColor,
                                ),
                              ),
                            ),
                          )
                        else
                          ...recentTrips.map(
                            (trip) => MinimalTripCard(
                              trip: trip,
                              theme: theme,
                              isMetric: isMetric,
                              onTap: () => _openTripDetail(context, trip),
                            ),
                          ),
                      ],
                    ),
        );
      },
    );
  }

  Widget _buildModeFilterBar(HudTheme theme) {
    final options = <(RideMode?, String, IconData?)>[
      (null, 'All', null),
      (RideMode.car, 'Car', RideMode.car.icon),
      (RideMode.motorbike, 'Motorbike', RideMode.motorbike.icon),
    ];

    final activeFg =
        ThemeData.estimateBrightnessForColor(theme.speedNormal) ==
                Brightness.dark
            ? Colors.white
            : Colors.black;

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: Row(
        children: options.map((entry) {
          final isSelected = _filterMode == entry.$1;
          return Expanded(
            child: GestureDetector(
              onTap: () {
                HapticFeedback.selectionClick();
                setState(() => _filterMode = entry.$1);
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: isSelected ? theme.speedNormal : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (entry.$3 != null) ...[
                      Icon(
                        entry.$3,
                        size: 15,
                        color: isSelected ? activeFg : theme.subtitleColor,
                      ),
                      const SizedBox(width: 5),
                    ],
                    Text(
                      entry.$2,
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? activeFg : theme.subtitleColor,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildSummaryKpis(
    List<TripRecord> trips,
    bool isMetric,
    HudTheme theme,
  ) {
    double totalKm = 0.0;
    int totalSeconds = 0;
    double peakSpeed = 0.0;

    for (final trip in trips) {
      totalKm += trip.distanceKm;
      totalSeconds += trip.movingDurationSeconds > 0
          ? trip.movingDurationSeconds
          : trip.durationSeconds;
      if (trip.topSpeedKmh > peakSpeed) {
        peakSpeed = trip.topSpeedKmh;
      }
    }

    final displayDistance =
        isMetric ? totalKm : UnitConverter.kmToMiles(totalKm);
    final distUnit = isMetric ? 'km' : 'mi';
    final displayPeak =
        isMetric ? peakSpeed : UnitConverter.kmhToMph(peakSpeed);
    final speedUnit = isMetric ? 'km/h' : 'mph';

    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildKpiTile(
                label: 'Total Distance',
                value: displayDistance.toStringAsFixed(1),
                unit: distUnit,
                theme: theme,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildKpiTile(
                label: 'Active Time',
                value: UnitConverter.formatMovingTime(totalSeconds),
                unit: '',
                theme: theme,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: _buildKpiTile(
                label: 'Peak Speed',
                value: displayPeak.toStringAsFixed(0),
                unit: speedUnit,
                theme: theme,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildKpiTile(
                label: 'Total Rides',
                value: '${trips.length}',
                unit: trips.length == 1 ? 'trip' : 'trips',
                theme: theme,
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildKpiTile({
    required String label,
    required String value,
    required String unit,
    required HudTheme theme,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11.5,
              color: theme.subtitleColor,
              fontWeight: FontWeight.w500,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.getTelemetryTextStyle(
                    fontSize: 21,
                    color: theme.textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 4),
                Text(
                  unit,
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.subtitleColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, HudTheme theme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 68,
              height: 68,
              decoration: BoxDecoration(
                color: theme.cardBackgroundColor,
                borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                border: Border.fromBorderSide(theme.cardBorderSide),
              ),
              child: Icon(
                Icons.route_rounded,
                size: 32,
                color: theme.subtitleColor,
              ),
            ),
            const SizedBox(height: 20),
            Text(
              'No Recorded Rides Yet',
              style: theme.getTelemetryTextStyle(
                fontSize: 19,
                color: theme.textColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Tap Start on the dashboard when you head out. Your distance, speed trends, and route history will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13.5,
                color: theme.subtitleColor,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 24),
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.textColor,
                side: theme.cardBorderSide,
                padding:
                    const EdgeInsets.symmetric(horizontal: 18, vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                ),
              ),
              icon: const Icon(Icons.arrow_back_rounded, size: 17),
              label: const Text('Back to Dashboard'),
              onPressed: () {
                HapticFeedback.selectionClick();
                Navigator.of(context).pop();
              },
            ),
          ],
        ),
      ),
    );
  }
}
