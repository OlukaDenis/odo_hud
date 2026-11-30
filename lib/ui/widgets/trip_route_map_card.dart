import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/constants/map_styles.dart';
import '../../core/theme/hud_theme.dart';
import '../../core/utils/route_polyline_builder.dart';
import '../../data/models/trip_record.dart';
import '../../models/route_point.dart';

/// Builds Start, Pause, and Finish [Marker]s for a recorded trip's route.
Set<Marker> buildTripRouteMarkers(TripRecord trip, List<RoutePoint> points) {
  if (points.isEmpty) return const {};
  final markers = <Marker>{};

  // Start marker
  final first = points.first;
  markers.add(
    Marker(
      markerId: const MarkerId('trip_start'),
      position: LatLng(first.latitude, first.longitude),
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      infoWindow: const InfoWindow(title: 'Ride Start'),
    ),
  );

  // Pause markers matched to nearest RoutePoint by timestamp
  final pauseEvents = trip.events.where((e) => e.type == 'pause').toList();
  for (int i = 0; i < pauseEvents.length; i++) {
    final pauseMs = pauseEvents[i].timestamp.millisecondsSinceEpoch;
    RoutePoint nearest = points.first;
    int bestDiff = (nearest.timestampMs - pauseMs).abs();
    for (final p in points) {
      final diff = (p.timestampMs - pauseMs).abs();
      if (diff < bestDiff) {
        bestDiff = diff;
        nearest = p;
      }
    }
    markers.add(
      Marker(
        markerId: MarkerId('trip_pause_$i'),
        position: LatLng(nearest.latitude, nearest.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
        infoWindow: InfoWindow(title: 'Rest Stop #${i + 1}'),
      ),
    );
  }

  // Finish marker
  if (points.length >= 2) {
    final last = points.last;
    markers.add(
      Marker(
        markerId: const MarkerId('trip_finish'),
        position: LatLng(last.latitude, last.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: const InfoWindow(title: 'Ride Finish'),
      ),
    );
  }

  return markers;
}

/// Interactive route map card displayed inside [TripDetailScreen].
///
/// Shows an auto-fitted Google Map with speed-colored route polylines,
/// Start/Pause/Finish markers, a speed-zone legend, and an expand button
/// to open [FullscreenRouteMapScreen]. Gracefully renders a clean fallback
/// for legacy rides recorded without GPS coordinates.
class TripRouteMapCard extends StatefulWidget {
  final TripRecord trip;
  final HudTheme theme;
  final bool isMetric;
  final VoidCallback? onExpand;

  /// Optional override used by widget tests to avoid platform view channels.
  final WidgetBuilder? mapBuilderOverride;

  const TripRouteMapCard({
    super.key,
    required this.trip,
    required this.theme,
    required this.isMetric,
    this.onExpand,
    this.mapBuilderOverride,
  });

  @override
  State<TripRouteMapCard> createState() => _TripRouteMapCardState();
}

class _TripRouteMapCardState extends State<TripRouteMapCard> {
  GoogleMapController? _controller;
  late List<RoutePoint> _points;

  @override
  void initState() {
    super.initState();
    _points = widget.trip.routePoints;
  }

  @override
  void didUpdateWidget(covariant TripRouteMapCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trip.routePointsJson != widget.trip.routePointsJson) {
      _points = widget.trip.routePoints;
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _fitRouteBounds() async {
    final controller = _controller;
    final bounds = RoutePolylineBuilder.computeBounds(_points);
    if (controller == null || bounds == null) return;
    try {
      await controller.animateCamera(
        CameraUpdate.newLatLngBounds(bounds, 48),
      );
    } catch (_) {
      // Retry once after layout completes if map dimensions weren't ready yet
      await Future.delayed(const Duration(milliseconds: 250));
      if (!mounted) return;
      try {
        await _controller?.animateCamera(
          CameraUpdate.newLatLngBounds(bounds, 48),
        );
      } catch (_) {}
    }
  }

  void _handleExpand() {
    HapticFeedback.selectionClick();
    if (widget.onExpand != null) {
      widget.onExpand!();
    } else {
      context.push('/history/route-map', extra: widget.trip);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = widget.theme;

    if (_points.isEmpty) {
      return _buildNoRouteFallback(theme);
    }

    final polylines = RoutePolylineBuilder.buildPolylines(
      points: _points,
      theme: theme,
      width: 5,
      idPrefix: 'detail_route',
    );
    final markers = buildTripRouteMarkers(widget.trip, _points);
    final initialTarget = LatLng(_points.first.latitude, _points.first.longitude);
    final mapStyle =
        theme.isDarkMode ? MapStyles.amoledDark : MapStyles.cleanLight;

    return Container(
      height: 224,
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.cardBorderColor, width: 1.2),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(15),
        child: Stack(
          children: [
            Positioned.fill(
              child: widget.mapBuilderOverride != null
                  ? widget.mapBuilderOverride!(context)
                  : GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: initialTarget,
                        zoom: 14.5,
                      ),
                      style: mapStyle,
                      mapType: MapType.normal,
                      myLocationEnabled: false,
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                      compassEnabled: false,
                      mapToolbarEnabled: false,
                      liteModeEnabled: false,
                      polylines: polylines,
                      markers: markers,
                      onMapCreated: (controller) {
                        _controller = controller;
                        _fitRouteBounds();
                      },
                    ),
            ),

            // Top-Left Route Badge
            Positioned(
              top: 10,
              left: 10,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 5,
                ),
                decoration: BoxDecoration(
                  color: (theme.isDarkMode
                          ? const Color(0xFF0D1016)
                          : Colors.white)
                      .withValues(alpha: 0.90),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: theme.cardBorderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.route_rounded,
                      size: 13,
                      color: RoutePolylineBuilder.colorForTier(
                        SpeedTier.normal,
                        theme,
                      ),
                    ),
                    const SizedBox(width: 5),
                    Text(
                      'ROUTE PATH',
                      style: theme.getTelemetryTextStyle(
                        fontSize: 10,
                        color: theme.textColor,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.7,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Top-Right Expand Fullscreen Button (44×44 touch target)
            Positioned(
              top: 10,
              right: 10,
              child: Tooltip(
                message: 'Inspect Route Fullscreen',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _handleExpand,
                    borderRadius: BorderRadius.circular(12),
                    child: Ink(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: (theme.isDarkMode
                                ? const Color(0xFF0D1016)
                                : Colors.white)
                            .withValues(alpha: 0.92),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: theme.cardBorderColor),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 2),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.open_in_full_rounded,
                        size: 18,
                        color: theme.textColor,
                      ),
                    ),
                  ),
                ),
              ),
            ),

            // Bottom-Left Speed-Zone Legend Pill
            Positioned(
              bottom: 10,
              left: 10,
              child: RouteSpeedLegendPill(
                theme: theme,
                isMetric: widget.isMetric,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoRouteFallback(HudTheme theme) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.cardBorderColor),
      ),
      child: Row(
        children: [
          Container(
            width: 42,
            height: 42,
            decoration: BoxDecoration(
              color: theme.isDarkMode
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.map_outlined,
              color: theme.subtitleColor,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'No GPS Route Path Recorded',
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: theme.textColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  'This ride was saved without GPS breadcrumbs. New rides automatically record your path.',
                  style: TextStyle(
                    fontSize: 11.5,
                    color: theme.subtitleColor,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Compact pill legend showing the Normal, Warning, and Critical speed colors.
class RouteSpeedLegendPill extends StatelessWidget {
  final HudTheme theme;
  final bool isMetric;

  const RouteSpeedLegendPill({
    super.key,
    required this.theme,
    required this.isMetric,
  });

  @override
  Widget build(BuildContext context) {
    final normalColor = RoutePolylineBuilder.colorForTier(
      SpeedTier.normal,
      theme,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: (theme.isDarkMode ? const Color(0xFF0D1016) : Colors.white)
            .withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: theme.cardBorderColor),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _buildDot(normalColor, 'Normal'),
          const SizedBox(width: 8),
          _buildDot(theme.speedWarning, 'Warn'),
          const SizedBox(width: 8),
          _buildDot(theme.speedCritical, 'High'),
        ],
      ),
    );
  }

  Widget _buildDot(Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w600,
            color: theme.subtitleColor,
          ),
        ),
      ],
    );
  }
}
