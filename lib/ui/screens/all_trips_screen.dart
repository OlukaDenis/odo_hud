import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';
import '../../data/database/isar_service.dart';
import '../../data/models/trip_record.dart';
import '../../models/ride_mode.dart';
import '../../models/trip_date_filter.dart';
import '../../providers/theme_provider.dart';
import '../../services/app_job_queue.dart';
import '../widgets/date_filter_sheet.dart';
import '../widgets/minimal_trip_card.dart';
import 'trip_detail_screen.dart';

/// Full scrollable archive of all recorded rides (`/history/all`),
/// with All / Car / Motorbike & Date Range filters, filtered CSV Export/Import,
/// and delete / clear-all controls.
class AllTripsScreen extends ConsumerStatefulWidget {
  final Stream<List<TripRecord>>? tripsStream;

  const AllTripsScreen({super.key, this.tripsStream});

  @override
  ConsumerState<AllTripsScreen> createState() => _AllTripsScreenState();
}

class _AllTripsScreenState extends ConsumerState<AllTripsScreen> {
  final IsarService _isarService = IsarService.instance;
  RideMode? _filterMode;
  TripDateFilter _dateFilter = TripDateFilter.allTime;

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

  Future<void> _pickDateFilter(BuildContext context, HudTheme theme) async {
    final picked = await DateFilterSheet.show(
      context,
      current: _dateFilter,
      theme: theme,
    );
    if (picked != null && mounted) {
      setState(() => _dateFilter = picked);
    }
  }

  Future<void> _exportFilteredCsv(
    BuildContext context,
    List<TripRecord> filtered,
  ) async {
    if (filtered.isEmpty) {
      _showToast(context, 'No trips match the current filter to export.');
      return;
    }
    final modeLabel = _filterMode?.label ?? 'All Modes';
    unawaited(
      AppJobQueue.instance.enqueueExportCsv(
        filtered,
        filterLabel: '$modeLabel · ${_dateFilter.displayLabel}',
      ),
    );
    _showToast(
      context,
      'Export queued — check notifications when ready.',
    );
  }

  Future<void> _importCsv(BuildContext context) async {
    final files = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: const ['csv'],
    );
    if (!context.mounted || files.isEmpty) return;
    final path = files.first.path;
    if (path == null || path.isEmpty) {
      _showToast(context, 'Unable to read selected file.');
      return;
    }
    unawaited(AppJobQueue.instance.enqueueImportCsv(path));
    _showToast(
      context,
      'Import queued — you\'ll be notified when finished.',
    );
  }

  void _showToast(BuildContext context, String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E1E1E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        ),
        content: Text(
          message,
          style: const TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }

  void _confirmDeleteTrip(
    BuildContext context,
    TripRecord trip,
    HudTheme theme,
  ) {
    HapticFeedback.selectionClick();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor:
            theme.isDarkMode ? const Color(0xFF16181E) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          side: theme.cardBorderSide,
        ),
        title: Text(
          'Delete Trip?',
          style: TextStyle(
            color: theme.textColor,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'Remove "${trip.title.isEmpty ? 'Recorded Trip' : trip.title}" from your history? This cannot be undone.',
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
            theme.isDarkMode ? const Color(0xFF16181E) : Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          side: theme.cardBorderSide,
        ),
        title: Text(
          'Clear All Trips?',
          style: TextStyle(
            color: theme.textColor,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Text(
          'This will permanently delete all recorded trips and route history.',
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
        final filtered = allTrips.where((t) {
          final modeOk =
              _filterMode == null || t.resolvedRideMode == _filterMode;
          final dateOk = _dateFilter.matches(t.startTime);
          return modeOk && dateOk;
        }).toList();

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
              'All Trips (${filtered.length})',
              style: theme.getTelemetryTextStyle(
                fontSize: 18,
                color: theme.textColor,
                fontWeight: FontWeight.w700,
              ),
            ),
            actions: [
              PopupMenuButton<String>(
                tooltip: 'Actions',
                icon: Icon(
                  Icons.more_vert_rounded,
                  color: theme.subtitleColor,
                  size: 21,
                ),
                color: theme.isDarkMode
                    ? const Color(0xFF1A1D24)
                    : Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  side: theme.cardBorderSide,
                ),
                onSelected: (value) {
                  if (value == 'export') {
                    _exportFilteredCsv(context, filtered);
                  } else if (value == 'import') {
                    _importCsv(context);
                  } else if (value == 'clear') {
                    _confirmClearAll(context, theme);
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'export',
                    child: Row(
                      children: [
                        Icon(
                          Icons.file_upload_outlined,
                          size: 18,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Export Filtered CSV (${filtered.length})',
                          style: TextStyle(
                            color: theme.textColor,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'import',
                    child: Row(
                      children: [
                        Icon(
                          Icons.file_download_outlined,
                          size: 18,
                          color: theme.textColor,
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'Import CSV Backup',
                          style: TextStyle(
                            color: theme.textColor,
                            fontSize: 13.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (allTrips.isNotEmpty)
                    const PopupMenuItem(
                      value: 'clear',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_sweep_rounded,
                            size: 18,
                            color: AppColors.criticalRed,
                          ),
                          SizedBox(width: 10),
                          Text(
                            'Clear All Trips',
                            style: TextStyle(
                              color: AppColors.criticalRed,
                              fontSize: 13.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 4),
            ],
          ),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: _buildFilterBar(theme),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: _buildDateFilterPill(context, theme),
              ),
              Expanded(
                child: filtered.isEmpty
                    ? Center(
                        child: Text(
                          'No trips match this filter',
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

  Widget _buildDateFilterPill(BuildContext context, HudTheme theme) {
    final isFiltered = _dateFilter.preset != TripDatePreset.allTime;
    return Material(
      color: theme.cardBackgroundColor,
      borderRadius: BorderRadius.circular(HudTheme.cardRadius),
      child: InkWell(
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        onTap: () => _pickDateFilter(context, theme),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(HudTheme.cardRadius),
            border: isFiltered
                ? Border.all(
                    color: theme.speedNormal.withValues(alpha: 0.55),
                    width: 0.9,
                  )
                : Border.fromBorderSide(theme.cardBorderSide),
          ),
          child: Row(
            children: [
              Icon(
                Icons.calendar_today_rounded,
                size: 14,
                color: isFiltered ? theme.speedNormal : theme.subtitleColor,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _dateFilter.displayLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: isFiltered ? FontWeight.w600 : FontWeight.w500,
                    color: theme.textColor,
                  ),
                ),
              ),
              if (isFiltered)
                GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _dateFilter = TripDateFilter.allTime);
                  },
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Icon(
                      Icons.close_rounded,
                      size: 16,
                      color: theme.subtitleColor,
                    ),
                  ),
                ),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 18,
                color: theme.subtitleColor,
              ),
            ],
          ),
        ),
      ),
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
