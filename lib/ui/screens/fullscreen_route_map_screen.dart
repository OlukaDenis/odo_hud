import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../core/theme/hud_theme.dart';
import '../../core/utils/route_polyline_builder.dart';
import '../../core/utils/unit_converter.dart';
import '../../data/models/trip_record.dart';
import '../../models/route_point.dart';
import '../../providers/map_theme_provider.dart';
import '../../providers/theme_provider.dart';
import '../widgets/settings/map_theme_selection_sheet.dart';
import '../widgets/trip_route_map_card.dart';

/// Fullscreen interactive route inspection screen launched from [TripDetailScreen].
class FullscreenRouteMapScreen extends ConsumerStatefulWidget {
  final TripRecord trip;
  final WidgetBuilder? mapBuilderOverride;

  const FullscreenRouteMapScreen({
    super.key,
    required this.trip,
    this.mapBuilderOverride,
  });

  @override
  ConsumerState<FullscreenRouteMapScreen> createState() =>
      _FullscreenRouteMapScreenState();
}

class _FullscreenRouteMapScreenState
    extends ConsumerState<FullscreenRouteMapScreen> {
  GoogleMapController? _controller;
  late final List<RoutePoint> _points;

  @override
  void initState() {
    super.initState();
    _points = widget.trip.routePoints;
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
        CameraUpdate.newLatLngBounds(bounds, 64),
      );
    } catch (_) {
      await Future.delayed(const Duration(milliseconds: 250));
      if (!mounted) return;
      try {
        await _controller?.animateCamera(
          CameraUpdate.newLatLngBounds(bounds, 64),
        );
      } catch (_) {}
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = ref.watch(hudThemeProvider);
    final mapTheme = ref.watch(mapThemeProvider);
    final isMetric = theme.isMetric;

    final polylines = RoutePolylineBuilder.buildPolylines(
      points: _points,
      theme: theme,
      isLightMap: mapTheme.isLightBackground,
      width: 6,
      idPrefix: 'fullscreen_route',
    );
    final markers = buildTripRouteMarkers(widget.trip, _points);
    final initialTarget = _points.isNotEmpty
        ? LatLng(_points.first.latitude, _points.first.longitude)
        : const LatLng(0.0, 0.0);

    final dist = isMetric
        ? '${widget.trip.distanceKm.toStringAsFixed(2)} km'
        : '${UnitConverter.kmToMiles(widget.trip.distanceKm).toStringAsFixed(2)} mi';
    final duration = UnitConverter.formatMovingTime(
      widget.trip.movingDurationSeconds > 0
          ? widget.trip.movingDurationSeconds
          : widget.trip.durationSeconds,
    );
    final avgSpeed = isMetric
        ? '${widget.trip.avgSpeedKmh.toStringAsFixed(1)} km/h'
        : '${UnitConverter.kmhToMph(widget.trip.avgSpeedKmh).toStringAsFixed(1)} mph';
    final topSpeed = isMetric
        ? '${widget.trip.topSpeedKmh.toStringAsFixed(1)} km/h'
        : '${UnitConverter.kmhToMph(widget.trip.topSpeedKmh).toStringAsFixed(1)} mph';

    return Scaffold(
      backgroundColor: theme.backgroundColor,
      body: SizedBox.expand(
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Full-bleed edge-to-edge map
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
                      compassEnabled: true,
                      mapToolbarEnabled: false,
                      polylines: polylines,
                      markers: markers,
                      onMapCreated: (controller) {
                        _controller = controller;
                        _fitRouteBounds();
                      },
                    ),
            ),

            // Top SafeArea Header (explicitly Positioned so Stack stays full-screen)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildControlButton(
                        icon: Icons.arrow_back_ios_new_rounded,
                        tooltip: 'Back',
                        theme: theme,
                        onTap: () {
                          HapticFeedback.selectionClick();
                          Navigator.of(context).pop();
                        },
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Container(
                          height: 44,
                          padding: const EdgeInsets.symmetric(horizontal: 14),
                          alignment: Alignment.centerLeft,
                          decoration: BoxDecoration(
                            color: (theme.isDarkMode
                                    ? const Color(0xFF0D1016)
                                    : Colors.white)
                                .withValues(alpha: 0.92),
                            borderRadius:
                                BorderRadius.circular(HudTheme.cardRadius),
                            border: Border.fromBorderSide(theme.cardBorderSide),
                          ),
                          child: Text(
                            widget.trip.title.isEmpty
                                ? 'Recorded Trip'
                                : widget.trip.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.getTelemetryTextStyle(
                              fontSize: 14,
                              color: theme.textColor,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _buildControlButton(
                            icon: Icons.fit_screen_rounded,
                            tooltip: 'Fit Entire Route',
                            theme: theme,
                            onTap: () {
                              HapticFeedback.selectionClick();
                              _fitRouteBounds();
                            },
                          ),
                          const SizedBox(height: 8),
                          _buildControlButton(
                            icon: mapTheme.icon,
                            tooltip: 'Map Theme (${mapTheme.label})',
                            theme: theme,
                            onTap: () => MapThemeSelectionSheet.show(context),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // Bottom Floating Summary Footer
            Positioned(
              left: 16,
              right: 16,
              bottom: 16,
              child: SafeArea(
                top: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    RouteSpeedLegendPill(
                      theme: theme,
                      isMetric: isMetric,
                      isLightMap: mapTheme.isLightBackground,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: (theme.isDarkMode
                                ? const Color(0xFF0D1016)
                                : Colors.white)
                            .withValues(alpha: 0.94),
                        borderRadius:
                            BorderRadius.circular(HudTheme.cardRadius),
                        border: Border.fromBorderSide(theme.cardBorderSide),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.28),
                            blurRadius: 14,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: _buildFooterStat(
                              'DISTANCE',
                              dist,
                              theme,
                              highlight: true,
                            ),
                          ),
                          Expanded(
                            child: _buildFooterStat('TIME', duration, theme),
                          ),
                          Expanded(
                            child: _buildFooterStat('AVG', avgSpeed, theme),
                          ),
                          Expanded(
                            child: _buildFooterStat('PEAK', topSpeed, theme),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String tooltip,
    required HudTheme theme,
    required VoidCallback onTap,
  }) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          child: Ink(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: (theme.isDarkMode ? const Color(0xFF0D1016) : Colors.white)
                  .withValues(alpha: 0.92),
              borderRadius: BorderRadius.circular(HudTheme.cardRadius),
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
              icon,
              size: 19,
              color: theme.textColor,
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildFooterStat(
    String label,
    String value,
    HudTheme theme, {
    bool highlight = false,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 9.5,
            fontWeight: FontWeight.w700,
            color: theme.subtitleColor,
            letterSpacing: 0.6,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.getTelemetryTextStyle(
            fontSize: 13,
            color: highlight ? theme.speedNormal : theme.textColor,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}
