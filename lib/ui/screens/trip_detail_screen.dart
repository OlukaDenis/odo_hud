import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/constants/app_colors.dart';
import '../../core/theme/hud_theme.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/database/isar_service.dart';
import '../../data/models/trip_record.dart';
import '../../providers/theme_provider.dart';
import '../../services/geocoding_service.dart';
import '../widgets/trip_route_map_card.dart';

class TripDetailScreen extends ConsumerStatefulWidget {
  final TripRecord trip;
  final WidgetBuilder? mapBuilderOverride;

  const TripDetailScreen({
    super.key,
    required this.trip,
    this.mapBuilderOverride,
  });

  @override
  ConsumerState<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends ConsumerState<TripDetailScreen> {
  late TripRecord _trip;

  @override
  void initState() {
    super.initState();
    _trip = widget.trip;
    if (widget.mapBuilderOverride == null) {
      _resolveMissingEventAddresses();
    }
  }

  /// Lazily reverse-geocodes any trip events that have GPS coordinates but no
  /// cached address yet (e.g. recorded while offline), and persists them.
  Future<void> _resolveMissingEventAddresses() async {
    final events = _trip.events;
    if (events.isEmpty) return;

    bool updated = false;
    final resolved = List<TripEvent>.from(events);

    for (int i = 0; i < resolved.length; i++) {
      final ev = resolved[i];
      if (ev.hasCoordinates && (ev.address == null || ev.address!.isEmpty)) {
        final addr = await GeocodingService.instance.reverseGeocode(
          ev.latitude!,
          ev.longitude!,
        );
        if (addr != null && addr.isNotEmpty) {
          resolved[i] = ev.copyWith(address: addr);
          updated = true;
        }
      }
    }

    if (updated && mounted) {
      _trip.events = resolved;
      try {
        await IsarService.instance.saveTrip(_trip);
      } catch (_) {}
      if (mounted) setState(() {});
    }
  }

  void _editTitle() {
    final controller = TextEditingController(text: _trip.title);
    final theme = ref.read(hudThemeProvider);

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
          'Rename Trip',
          style: TextStyle(
            color: theme.textColor,
            fontSize: 17,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: TextField(
          controller: controller,
          autofocus: true,
          style: TextStyle(color: theme.textColor),
          decoration: InputDecoration(
            hintText: 'e.g. Work Commute, Sunset Spin...',
            hintStyle: TextStyle(color: theme.subtitleColor),
            enabledBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: theme.smoothCardBorderColor),
            ),
            focusedBorder: UnderlineInputBorder(
              borderSide: BorderSide(color: theme.speedNormal),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Cancel', style: TextStyle(color: theme.subtitleColor)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: theme.speedNormal,
              foregroundColor:
                  ThemeData.estimateBrightnessForColor(theme.speedNormal) ==
                          Brightness.dark
                      ? Colors.white
                      : Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              ),
            ),
            onPressed: () async {
              final newTitle = controller.text.trim();
              if (newTitle.isNotEmpty) {
                _trip.title = newTitle;
                await IsarService.instance.saveTrip(_trip);
                if (mounted) setState(() {});
              }
              if (ctx.mounted) Navigator.of(ctx).pop();
            },
            child: const Text(
              'Save',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _confirmDelete() {
    final theme = ref.read(hudThemeProvider);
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
          'Permanently remove "${_trip.title.isEmpty ? 'Recorded Trip' : _trip.title}" from your history? This cannot be undone.',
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
              await IsarService.instance.deleteTrip(_trip.id);
              HapticFeedback.heavyImpact();
              if (mounted) Navigator.of(context).pop();
            },
            child: const Text(
              'Delete',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  void _shareSummary(bool isMetric) {
    final dist = isMetric
        ? '${_trip.distanceKm.toStringAsFixed(2)} km'
        : '${UnitConverter.kmToMiles(_trip.distanceKm).toStringAsFixed(2)} mi';
    final movingTime = UnitConverter.formatMovingTime(
      _trip.movingDurationSeconds > 0
          ? _trip.movingDurationSeconds
          : _trip.durationSeconds,
    );
    final avgSpd = isMetric
        ? '${_trip.avgSpeedKmh.toStringAsFixed(1)} km/h'
        : '${UnitConverter.kmhToMph(_trip.avgSpeedKmh).toStringAsFixed(1)} mph';
    final maxSpd = isMetric
        ? '${_trip.topSpeedKmh.toStringAsFixed(1)} km/h'
        : '${UnitConverter.kmhToMph(_trip.topSpeedKmh).toStringAsFixed(1)} mph';

    final text = '${_trip.title.isEmpty ? 'Recorded Trip' : _trip.title} (${_trip.resolvedRideMode.label})\n'
        'Distance: $dist\n'
        'Moving Time: $movingTime\n'
        'Avg Speed: $avgSpd (Peak: $maxSpd)\n'
        'Tracked with OdoHUD';

    Clipboard.setData(ClipboardData(text: text));
    HapticFeedback.mediumImpact();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: const Color(0xFF1E1E1E),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        ),
        content: const Text(
          'Trip summary copied to clipboard',
          style: TextStyle(color: Colors.white, fontSize: 13),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(hudThemeProvider);
    final isMetric = theme.isMetric;

    final dateStr = DateFormat('EEE, MMM d, yyyy').format(_trip.startTime);
    final startTimeStr = DateFormat('h:mm a').format(_trip.startTime);
    final endTimeStr = _trip.endTime != null
        ? DateFormat('h:mm a').format(_trip.endTime!)
        : 'In progress';

    final dist = isMetric
        ? _trip.distanceKm
        : UnitConverter.kmToMiles(_trip.distanceKm);
    final distUnit = isMetric ? 'km' : 'mi';

    final avgSpeed = isMetric
        ? _trip.avgSpeedKmh
        : UnitConverter.kmhToMph(_trip.avgSpeedKmh);
    final maxSpeed = isMetric
        ? _trip.topSpeedKmh
        : UnitConverter.kmhToMph(_trip.topSpeedKmh);
    final speedUnit = isMetric ? 'km/h' : 'mph';

    final totalElapsed = _trip.durationSeconds;
    final movingSec = _trip.movingDurationSeconds > 0
        ? _trip.movingDurationSeconds
        : _trip.durationSeconds;
    final pauseSec = _trip.pauseDurationSeconds > 0
        ? _trip.pauseDurationSeconds
        : (totalElapsed > movingSec ? totalElapsed - movingSec : 0);

    final events = _trip.events;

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
          'Trip Details',
          style: theme.getTelemetryTextStyle(
            fontSize: 18,
            color: theme.textColor,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Copy summary',
            icon: Icon(
              Icons.ios_share_rounded,
              color: theme.subtitleColor,
              size: 20,
            ),
            onPressed: () => _shareSummary(isMetric),
          ),
          IconButton(
            tooltip: 'Delete trip',
            icon: Icon(
              Icons.delete_outline_rounded,
              color: theme.subtitleColor,
              size: 21,
            ),
            onPressed: _confirmDelete,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 36),
        children: [
          // 1. Clean Editorial Title & Metadata Header
          _buildEditorialHeader(dateStr, startTimeStr, endTimeStr, theme),
          const SizedBox(height: 14),

          // 2. Recorded Route Map Card (Interactive + Expand to Fullscreen)
          TripRouteMapCard(
            trip: _trip,
            theme: theme,
            isMetric: isMetric,
            mapBuilderOverride: widget.mapBuilderOverride,
          ),
          const SizedBox(height: 12),

          // 3. Editorial 2×2 KPI Grid (matching Ride Summary)
          _buildKpiGrid(
            dist: dist,
            distUnit: distUnit,
            movingSec: movingSec,
            avgSpeed: avgSpeed,
            maxSpeed: maxSpeed,
            speedUnit: speedUnit,
            theme: theme,
          ),
          const SizedBox(height: 12),

          // 4. Ride Tempo & Rest Breakdown
          _buildTempoCard(
            movingSec: movingSec,
            pauseSec: pauseSec,
            totalElapsed: totalElapsed,
            theme: theme,
          ),
          const SizedBox(height: 12),

          // 5. Journey Timeline with Resolved Location Addresses
          _buildJourneyTimeline(events, isMetric, distUnit, theme),
        ],
      ),
    );
  }

  Widget _buildEditorialHeader(
    String dateStr,
    String startTimeStr,
    String endTimeStr,
    HudTheme theme,
  ) {
    final mode = _trip.resolvedRideMode;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 2),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  _trip.title.isEmpty ? 'Recorded Trip' : _trip.title,
                  style: theme.getTelemetryTextStyle(
                    fontSize: 22,
                    color: theme.textColor,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                tooltip: 'Rename trip',
                visualDensity: VisualDensity.compact,
                icon: Icon(
                  Icons.edit_outlined,
                  size: 18,
                  color: theme.subtitleColor,
                ),
                onPressed: _editTitle,
              ),
            ],
          ),
          const SizedBox(height: 4),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.fromBorderSide(theme.cardBorderSide),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(mode.icon, size: 13, color: theme.textColor),
                    const SizedBox(width: 4),
                    Text(
                      mode.label,
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: theme.textColor,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                '$dateStr  ·  $startTimeStr → $endTimeStr',
                style: TextStyle(
                  fontSize: 12.5,
                  color: theme.subtitleColor,
                  fontWeight: FontWeight.w400,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildKpiGrid({
    required double dist,
    required String distUnit,
    required int movingSec,
    required double avgSpeed,
    required double maxSpeed,
    required String speedUnit,
    required HudTheme theme,
  }) {
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: _buildKpiTile(
                label: 'Total Distance',
                value: dist.toStringAsFixed(2),
                unit: distUnit,
                theme: theme,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildKpiTile(
                label: 'Moving Time',
                value: UnitConverter.formatMovingTime(movingSec),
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
                label: 'Average Speed',
                value: avgSpeed.toStringAsFixed(1),
                unit: speedUnit,
                theme: theme,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _buildKpiTile(
                label: 'Peak Speed',
                value: maxSpeed.toStringAsFixed(1),
                unit: speedUnit,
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

  Widget _buildTempoCard({
    required int movingSec,
    required int pauseSec,
    required int totalElapsed,
    required HudTheme theme,
  }) {
    final effectiveTotal =
        (movingSec + pauseSec) > 0 ? (movingSec + pauseSec) : 1;
    final movingRatio = (movingSec / effectiveTotal).clamp(0.0, 1.0);
    final pauseRatio = (pauseSec / effectiveTotal).clamp(0.0, 1.0);
    final activeBarColor =
        !theme.isDarkMode && theme.speedNormal.computeLuminance() > 0.78
            ? const Color(0xFF028AC4)
            : theme.speedNormal;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'TRIP TEMPO & REST TIME',
                style: TextStyle(
                  fontSize: 11,
                  color: theme.subtitleColor,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.7,
                ),
              ),
              Text(
                'Total ${UnitConverter.formatMovingTime(totalElapsed > 0 ? totalElapsed : effectiveTotal)}',
                style: theme.getTelemetryTextStyle(
                  fontSize: 12,
                  color: theme.textColor,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: SizedBox(
              height: 6,
              child: Row(
                children: [
                  Flexible(
                    flex: (movingRatio * 100).toInt().clamp(1, 100),
                    child: Container(color: activeBarColor),
                  ),
                  if (pauseSec > 0)
                    Flexible(
                      flex: (pauseRatio * 100).toInt().clamp(1, 100),
                      child: Container(color: AppColors.warningAmber),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: BoxDecoration(
                      color: activeBarColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'In Motion: ${UnitConverter.formatMovingTime(movingSec)} (${(movingRatio * 100).toStringAsFixed(0)}%)',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.textColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 7,
                    height: 7,
                    decoration: const BoxDecoration(
                      color: AppColors.warningAmber,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    'Stopped / Idle: ${UnitConverter.formatMovingTime(pauseSec)}',
                    style: TextStyle(
                      fontSize: 12,
                      color: theme.subtitleColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildJourneyTimeline(
    List<TripEvent> events,
    bool isMetric,
    String distUnit,
    HudTheme theme,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'JOURNEY TIMELINE & EVENTS',
            style: TextStyle(
              fontSize: 11,
              color: theme.subtitleColor,
              fontWeight: FontWeight.w600,
              letterSpacing: 0.7,
            ),
          ),
          const SizedBox(height: 14),
          if (events.isEmpty)
            _buildFallbackTimeline(isMetric, distUnit, theme)
          else
            ...List.generate(events.length, (index) {
              return _buildTimelineItem(
                event: events[index],
                isLast: index == events.length - 1,
                isMetric: isMetric,
                distUnit: distUnit,
                theme: theme,
              );
            }),
        ],
      ),
    );
  }

  Widget _buildTimelineItem({
    required TripEvent event,
    required bool isLast,
    required bool isMetric,
    required String distUnit,
    required HudTheme theme,
  }) {
    Color dotColor;
    String title;
    final timeStr = DateFormat('h:mm a').format(event.timestamp);
    final eventDist = isMetric
        ? event.distanceKm
        : UnitConverter.kmToMiles(event.distanceKm);
    final distStr = '${eventDist.toStringAsFixed(2)} $distUnit';

    switch (event.type) {
      case 'start':
        dotColor = AppColors.gpsLocked;
        title = 'Trip Started';
        break;
      case 'pause':
        dotColor = AppColors.warningAmber;
        title = 'Trip Paused / Rest Stop';
        break;
      case 'resume':
        dotColor = const Color(0xFF34D399);
        title = 'Trip Resumed';
        break;
      case 'stop':
        dotColor = AppColors.criticalRed;
        title = 'Trip Finished & Saved';
        break;
      default:
        dotColor = theme.subtitleColor;
        title = event.type;
    }

    final locationText = (event.address != null && event.address!.isNotEmpty)
        ? event.address!
        : (event.hasCoordinates
            ? UnitConverter.formatCoordinates(event.latitude!, event.longitude!)
            : null);

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 20,
            child: Column(
              children: [
                const SizedBox(height: 4),
                Container(
                  width: 9,
                  height: 9,
                  decoration: BoxDecoration(
                    color: dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                if (!isLast)
                  Expanded(
                    child: Container(
                      width: 1.5,
                      margin: const EdgeInsets.symmetric(vertical: 3),
                      color: theme.dividerColor,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: EdgeInsets.only(bottom: isLast ? 2 : 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 13.5,
                          color: theme.textColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        timeStr,
                        style: theme.getTelemetryTextStyle(
                          fontSize: 11.5,
                          color: theme.subtitleColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 2),
                  if (locationText != null)
                    Row(
                      children: [
                        Icon(
                          Icons.place_outlined,
                          size: 13,
                          color: theme.subtitleColor,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            locationText,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: theme.subtitleColor,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          distStr,
                          style: theme.getTelemetryTextStyle(
                            fontSize: 11,
                            color: theme.subtitleColor,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      'At $distStr',
                      style: TextStyle(
                        fontSize: 12,
                        color: theme.subtitleColor,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFallbackTimeline(
    bool isMetric,
    String distUnit,
    HudTheme theme,
  ) {
    final startEvent = TripEvent(
      type: 'start',
      timestamp: _trip.startTime,
      distanceKm: 0.0,
    );
    final stopEvent = TripEvent(
      type: 'stop',
      timestamp: _trip.endTime ?? _trip.startTime,
      distanceKm: _trip.distanceKm,
    );
    return Column(
      children: [
        _buildTimelineItem(
          event: startEvent,
          isLast: false,
          isMetric: isMetric,
          distUnit: distUnit,
          theme: theme,
        ),
        _buildTimelineItem(
          event: stopEvent,
          isLast: true,
          isMetric: isMetric,
          distUnit: distUnit,
          theme: theme,
        ),
      ],
    );
  }
}
