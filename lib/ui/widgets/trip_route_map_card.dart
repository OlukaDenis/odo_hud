import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/theme/hud_theme.dart';
import '../../core/utils/route_polyline_builder.dart';
import '../../data/models/trip_record.dart';
import '../../models/route_point.dart';
import '../../providers/map_theme_provider.dart';

/// Builds Start, Pause, and Finish [Marker]s for a recorded trip's route.
Set<Marker> buildTripRouteMarkers(TripRecord trip, List<RoutePoint> points) {
  if (points.isEmpty) return const {};
  final markers = <Marker>{};

  final first = points.first;
  markers.add(
    Marker(
      markerId: const MarkerId('trip_start'),
      position: LatLng(first.latitude, first.longitude),
      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
      infoWindow: const InfoWindow(title: 'Trip Start'),
    ),
  );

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

  if (points.length >= 2) {
    final last = points.last;
    markers.add(
      Marker(
        markerId: const MarkerId('trip_finish'),
        position: LatLng(last.latitude, last.longitude),
        icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        infoWindow: const InfoWindow(title: 'Trip Finish'),
      ),
    );
  }

  return markers;
}

/// Interactive route map card displayed inside [TripDetailScreen].
class TripRouteMapCard extends ConsumerStatefulWidget {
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
  ConsumerState<TripRouteMapCard> createState() => _TripRouteMapCardState();
}

class _TripRouteMapCardState extends ConsumerState<TripRouteMapCard> {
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
    final mapTheme = ref.watch(mapThemeProvider);

    if (_points.isEmpty) {
      return _buildNoRouteFallback(theme);
    }

    final polylines = RoutePolylineBuilder.buildPolylines(
      points: _points,
      theme: theme,
      isLightMap: mapTheme.isLightBackground,
      width: 5,
      idPrefix: 'detail_route',
    );
    final markers = buildTripRouteMarkers(widget.trip, _points);
    final initialTarget = LatLng(_points.first.latitude, _points.first.longitude);

    return Container(
      height: 224,
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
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
                      style: mapTheme.mapStyleJson,
                      mapType: mapTheme.mapType,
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
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  border: Border.fromBorderSide(theme.cardBorderSide),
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
                        isLightMap: mapTheme.isLightBackground,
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

            // Top-Right Expand Fullscreen Button
            Positioned(
              top: 10,
              right: 10,
              child: Tooltip(
                message: 'Inspect Route Fullscreen',
                child: Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: _handleExpand,
                    borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                    child: Ink(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: (theme.isDarkMode
                                ? const Color(0xFF0D1016)
                                : Colors.white)
                            .withValues(alpha: 0.92),
                        borderRadius:
                            BorderRadius.circular(HudTheme.cardRadius),
                        border: Border.fromBorderSide(theme.cardBorderSide),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.22),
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
                isLightMap: mapTheme.isLightBackground,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoRouteFallback(HudTheme theme) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: theme.cardBackgroundColor,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: theme.isDarkMode
                  ? Colors.white.withValues(alpha: 0.06)
                  : Colors.black.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(HudTheme.cardRadius),
            ),
            child: Icon(
              Icons.map_outlined,
              color: theme.subtitleColor,
              size: 20,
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
                  'This trip was saved without GPS breadcrumbs. New trips automatically record your path.',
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
  final bool? isLightMap;

  const RouteSpeedLegendPill({
    super.key,
    required this.theme,
    required this.isMetric,
    this.isLightMap,
  });

  @override
  Widget build(BuildContext context) {
    final normalColor = RoutePolylineBuilder.colorForTier(
      SpeedTier.normal,
      theme,
      isLightMap: isLightMap,
    );
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: (theme.isDarkMode ? const Color(0xFF0D1016) : Colors.white)
            .withValues(alpha: 0.90),
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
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
