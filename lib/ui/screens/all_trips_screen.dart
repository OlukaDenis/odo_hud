import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';
import '../../data/database/isar_service.dart';
import '../../data/models/trip_record.dart';
import '../../models/ride_mode.dart';
import '../../providers/theme_provider.dart';
import '../widgets/minimal_trip_card.dart';
import 'trip_detail_screen.dart';

/// Full scrollable archive of all recorded rides (`/history/all`),
/// with All / Car / Motorbike filtering, delete, and clear-all actions.
class AllTripsScreen extends ConsumerStatefulWidget {
  final Stream<List<TripRecord>>? tripsStream;

  const AllTripsScreen({super.key, this.tripsStream});

  @override
  ConsumerState<AllTripsScreen> createState() => _AllTripsScreenState();
}

class _AllTripsScreenState extends ConsumerState<AllTripsScreen> {
  final IsarService _isarService = IsarService.instance;
  RideMode? _filterMode;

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

  void _confirmDeleteTrip(BuildContext context, TripRecord trip, HudTheme theme) {
    HapticFeedback.selectionClick();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            theme.isDarkMode ? const Color(0xFF161616) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          side: theme.cardBorderSide,
        ),
        title: Text(
          'Delete Ride?',
          style: TextStyle(
            color: theme.textColor,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Remove "${trip.title.isEmpty ? 'Recorded Ride' : trip.title}" from your history? This cannot be undone.',
          style: TextStyle(color: theme.subtitleColor, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: TextStyle(color: theme.subtitleColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.criticalRed,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              ),
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await _isarService.deleteTrip(trip.id);
              HapticFeedback.heavyImpact();
            },
            child: const Text('Delete'),
          ),
        ],
      ),
    );
  }

  void _confirmClearAll(BuildContext context, HudTheme theme) {
    HapticFeedback.selectionClick();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            theme.isDarkMode ? const Color(0xFF161616) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          side: theme.cardBorderSide,
        ),
        title: Text(
          'Clear All Rides?',
          style: TextStyle(
            color: theme.textColor,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'This will permanently delete all recorded rides and route history.',
          style: TextStyle(color: theme.subtitleColor, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: TextStyle(color: theme.subtitleColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.criticalRed,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              ),
            ),
            onPressed: () async {
              Navigator.of(ctx).pop();
              await _isarService.clearAllTrips();
              HapticFeedback.heavyImpact();
            },
            child: const Text('Clear All'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(hudThemeProvider);
    final isMetric = theme.isMetric;

    return StreamBuilder<List<TripRecord>>(
      stream: _effectiveStream,
      builder: (context, snapshot) {
        final allTrips = snapshot.data ?? [];
        final filtered = _filterMode == null
            ? allTrips
            : allTrips
                .where((t) => t.resolvedRideMode == _filterMode)
                .toList();

        return Scaffold(
          backgroundColor: theme.backgroundColor,
          appBar: AppBar(
            backgroundColor: theme.backgroundColor,
            elevation: 0,
            scrolledUnderElevation: 0,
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
              'All Rides (${filtered.length})',
              style: theme.getTelemetryTextStyle(
                fontSize: 18,
                color: theme.textColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            actions: [
              if (allTrips.isNotEmpty)
                IconButton(
                  tooltip: 'Clear All Rides',
                  icon: Icon(
                    Icons.delete_sweep_rounded,
                    color: theme.subtitleColor,
                    size: 21,
                  ),
                  onPressed: () => _confirmClearAll(context, theme),
                ),
              const SizedBox(width: 6),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                child: _buildFilterBar(theme),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No rides found',
                          style: TextStyle(
                            color: theme.subtitleColor,
                            fontSize: 14,
                          ),
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 28),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final trip = filtered[index];
                          return MinimalTripCard(
                            trip: trip,
                            theme: theme,
                            isMetric: isMetric,
                            onTap: () => _openTripDetail(context, trip),
                            onDelete: () =>
                                _confirmDeleteTrip(context, trip, theme),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildFilterBar(HudTheme theme) {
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
}
