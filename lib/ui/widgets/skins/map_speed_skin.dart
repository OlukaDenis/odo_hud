import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/theme/hud_theme.dart';
import '../../../core/utils/route_polyline_builder.dart';
import '../../../models/map_theme_option.dart';
import '../../../models/telemetry_state.dart';
import '../../../providers/map_theme_provider.dart';
import '../../../providers/telemetry_provider.dart';
import '../settings/map_theme_selection_sheet.dart';

/// 4th Speedometer Skin: Live Google Maps Navigation View.
///
/// Defaults to North-Up (fixed bearing 0°) and Light map theme (adjustable in
/// Settings or via the bottom-right layer button). Renders an enlarged
/// bottom-left Speed Pill and bottom-right map controls for thumb ergonomics.
class MapSpeedSkin extends ConsumerStatefulWidget {
  final double currentSpeed;
  final double speedKmh;
  final bool isMetric;
  final HudTheme theme;

  /// Optional override used by widget tests to avoid platform view channels.
  final WidgetBuilder? mapBuilderOverride;

  const MapSpeedSkin({
    super.key,
    required this.currentSpeed,
    required this.speedKmh,
    required this.isMetric,
    required this.theme,
    this.mapBuilderOverride,
  });

  @override
  ConsumerState<MapSpeedSkin> createState() => _MapSpeedSkinState();
}

class _MapSpeedSkinState extends ConsumerState<MapSpeedSkin> {
  static const LatLng _fallbackCenter = LatLng(0.0, 0.0);

  /// Minimum vehicle speed (km/h) before Heading-Up mode rotates camera bearing.
  static const double _minBearingRotationSpeedKmh = 5.0;

  /// Minimum angular delta (degrees) to animate a bearing update in Heading-Up mode.
  static const double _minBearingDeltaDegrees = 8.0;

  GoogleMapController? _mapController;
  bool _isAutoFollowing = true;
  bool _isHeadingUp = false; // Default North-Up so map never spins erratically
  bool _isProgrammaticMove = false;
  Timer? _programmaticResetTimer;

  // Memoized polylines
  Set<Polyline> _cachedPolylines = const {};
  int _lastRouteRevision = -1;
  int _lastThemeSignature = -1;

  double _lastCameraLat = 0.0;
  double _lastCameraLng = 0.0;
  double _lastCameraBearing = 0.0;

  @override
  void dispose() {
    _programmaticResetTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  int _computeThemeSignature(HudTheme theme, MapThemeOption mapTheme) {
    return Object.hash(
      mapTheme,
      theme.isDarkMode,
      theme.speedNormal.toARGB32(),
      theme.speedWarning.toARGB32(),
      theme.speedCritical.toARGB32(),
      theme.warningThresholdKmh,
      theme.criticalThresholdKmh,
    );
  }

  void _syncPolylines(
    TelemetryState telemetry,
    HudTheme theme,
    MapThemeOption mapTheme,
  ) {
    final themeSig = _computeThemeSignature(theme, mapTheme);
    if (telemetry.routeRevision == _lastRouteRevision &&
        themeSig == _lastThemeSignature) {
      return;
    }
    _lastRouteRevision = telemetry.routeRevision;
    _lastThemeSignature = themeSig;
    _cachedPolylines = RoutePolylineBuilder.buildPolylines(
      points: telemetry.activeRoutePoints,
      theme: theme,
      isLightMap: mapTheme.isLightBackground,
      width: 6,
      idPrefix: 'live_route',
    );
  }

  Set<Marker> _buildMarkers(TelemetryState telemetry) {
    final markers = <Marker>{};
    if (telemetry.activeRoutePoints.isNotEmpty) {
      final start = telemetry.activeRoutePoints.first;
      markers.add(
        Marker(
          markerId: const MarkerId('live_trip_start'),
          position: LatLng(start.latitude, start.longitude),
          icon: BitmapDescriptor.defaultMarkerWithHue(
            BitmapDescriptor.hueGreen,
          ),
          infoWindow: const InfoWindow(title: 'Trip Start'),
        ),
      );
    }
    return markers;
  }

  double _shortestAngleDiff(double a, double b) {
    return (((a - b + 540.0) % 360.0) - 180.0).abs();
  }

  Future<void> _animateCameraToUser(
    double lat,
    double lng,
    double heading,
    double speedKmh, {
    bool force = false,
  }) async {
    final controller = _mapController;
    if (controller == null) return;
    if (lat == 0.0 && lng == 0.0) return;

    // Determine target bearing cleanly:
    // - In North-Up mode: strictly 0° (never rotates)
    // - In Heading-Up mode: only rotate when actually moving >= 5 km/h
    //   and heading shifted by >= 8° to eliminate jitter/spinning.
    double targetBearing = 0.0;
    if (_isHeadingUp) {
      if (speedKmh >= _minBearingRotationSpeedKmh &&
          (force || _shortestAngleDiff(heading, _lastCameraBearing) >= _minBearingDeltaDegrees)) {
        targetBearing = heading;
      } else {
        targetBearing = _lastCameraBearing;
      }
    }

    final movedEnough = (lat - _lastCameraLat).abs() >= 0.00001 ||
        (lng - _lastCameraLng).abs() >= 0.00001;
    final rotatedEnough =
        _shortestAngleDiff(targetBearing, _lastCameraBearing) >= 1.0;

    if (!force && !movedEnough && !rotatedEnough) {
      return;
    }

    _lastCameraLat = lat;
    _lastCameraLng = lng;
    _lastCameraBearing = targetBearing;

    _isProgrammaticMove = true;
    _programmaticResetTimer?.cancel();
    _programmaticResetTimer = Timer(const Duration(milliseconds: 650), () {
      _isProgrammaticMove = false;
    });

    try {
      await controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(lat, lng),
            zoom: _isHeadingUp ? 17.0 : 16.2,
            tilt: _isHeadingUp ? 40.0 : 0.0,
            bearing: targetBearing,
          ),
        ),
      );
    } catch (_) {
      _isProgrammaticMove = false;
    }
  }

  void _recenterCamera(TelemetryState telemetry) {
    HapticFeedback.selectionClick();
    setState(() {
      _isAutoFollowing = true;
    });
    if (telemetry.latitude != 0.0 || telemetry.longitude != 0.0) {
      _animateCameraToUser(
        telemetry.latitude,
        telemetry.longitude,
        telemetry.headingDegrees,
        telemetry.currentSpeedKmh,
        force: true,
      );
    }
  }

  void _toggleHeadingMode(TelemetryState telemetry) {
    HapticFeedback.selectionClick();
    setState(() {
      _isHeadingUp = !_isHeadingUp;
      if (!_isHeadingUp) {
        _lastCameraBearing = 0.0;
      }
      _isAutoFollowing = true;
    });
    if (telemetry.latitude != 0.0 || telemetry.longitude != 0.0) {
      _animateCameraToUser(
        telemetry.latitude,
        telemetry.longitude,
        telemetry.headingDegrees,
        telemetry.currentSpeedKmh,
        force: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final telemetry = ref.watch(telemetryProvider);
    final mapTheme = ref.watch(mapThemeProvider);
    final theme = widget.theme;

    _syncPolylines(telemetry, theme, mapTheme);

    if (_isAutoFollowing &&
        telemetry.isGpsLocked &&
        (telemetry.latitude != 0.0 || telemetry.longitude != 0.0)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isAutoFollowing) {
          _animateCameraToUser(
            telemetry.latitude,
            telemetry.longitude,
            telemetry.headingDegrees,
            telemetry.currentSpeedKmh,
          );
        }
      });
    }

    final hasValidCoords =
        telemetry.latitude != 0.0 || telemetry.longitude != 0.0;
    final initialTarget = hasValidCoords
        ? LatLng(telemetry.latitude, telemetry.longitude)
        : _fallbackCenter;

    final speedColor = theme.getSpeedColor(widget.speedKmh);
    final speedText = widget.currentSpeed.round().toString();
    final unitText = widget.isMetric ? 'KM/H' : 'MPH';

    Widget mapContent = ClipRRect(
      borderRadius: BorderRadius.circular(HudTheme.cardRadius),
      child: Stack(
        children: [
          Positioned.fill(
            child: widget.mapBuilderOverride != null
                ? widget.mapBuilderOverride!(context)
                : GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: initialTarget,
                      zoom: hasValidCoords ? 16.2 : 2.0,
                      tilt: 0.0,
                      bearing: 0.0,
                    ),
                    style: mapTheme.mapStyleJson,
                    mapType: mapTheme.mapType,
                    myLocationEnabled: telemetry.isRecordingTrip,
                    myLocationButtonEnabled: false,
                    compassEnabled: false,
                    zoomControlsEnabled: false,
                    mapToolbarEnabled: false,
                    rotateGesturesEnabled: true,
                    tiltGesturesEnabled: true,
                    polylines: _cachedPolylines,
                    markers: _buildMarkers(telemetry),
                    onMapCreated: (controller) {
                      _mapController = controller;
                      if (hasValidCoords) {
                        _animateCameraToUser(
                          telemetry.latitude,
                          telemetry.longitude,
                          telemetry.headingDegrees,
                          telemetry.currentSpeedKmh,
                          force: true,
                        );
                      }
                    },
                    onCameraMoveStarted: () {
                      if (!_isProgrammaticMove && _isAutoFollowing) {
                        setState(() {
                          _isAutoFollowing = false;
                        });
                      }
                    },
                  ),
          ),

          // Status Pill when idle or waiting for initial GPS lock
          if (!hasValidCoords)
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(HudTheme.cardRadius),
                  border: Border.fromBorderSide(theme.cardBorderSide),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (telemetry.isRecordingTrip) ...[
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.gpsSearching,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Acquiring GPS location...',
                        style: theme.getTelemetryTextStyle(
                          fontSize: 12,
                          color: theme.textColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ] else ...[
                      Icon(
                        Icons.play_circle_outline_rounded,
                        size: 16,
                        color: theme.subtitleColor,
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Tap Start to track route',
                        style: theme.getTelemetryTextStyle(
                          fontSize: 12,
                          color: theme.textColor,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),

          // Bottom-Left: Enlarged High-Contrast Floating Speed Pill
          Positioned(
            bottom: 10,
            left: 10,
            child: _buildSpeedPill(
              speedText: speedText,
              unitText: unitText,
              speedColor: speedColor,
              theme: theme,
            ),
          ),

          // Bottom-Right: Map Controls stacked upward from the bottom
          Positioned(
            bottom: 10,
            right: 10,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildMapControlButton(
                  icon: mapTheme.icon,
                  tooltip: 'Map Theme (${mapTheme.label})',
                  isActive: false,
                  theme: theme,
                  onTap: () => MapThemeSelectionSheet.show(context),
                ),
                const SizedBox(height: 8),
                _buildMapControlButton(
                  icon: _isHeadingUp
                      ? Icons.navigation_rounded
                      : Icons.explore_outlined,
                  tooltip: _isHeadingUp
                      ? 'Heading-Up Active (Tap for North-Up)'
                      : 'North-Up Locked (Tap for Heading-Up)',
                  isActive: _isHeadingUp,
                  theme: theme,
                  onTap: () => _toggleHeadingMode(telemetry),
                ),
                const SizedBox(height: 8),
                _buildMapControlButton(
                  icon: _isAutoFollowing
                      ? Icons.my_location_rounded
                      : Icons.location_searching_rounded,
                  tooltip: _isAutoFollowing
                      ? 'Auto-Following GPS'
                      : 'Recenter on Location',
                  isActive: !_isAutoFollowing,
                  highlightAccent: !_isAutoFollowing,
                  theme: theme,
                  onTap: () => _recenterCamera(telemetry),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    if (telemetry.isHudMirrored) {
      mapContent = Transform(
        alignment: Alignment.center,
        transform: Matrix4.diagonal3Values(-1.0, 1.0, 1.0),
        child: mapContent,
      );
    }

    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 2, 14, 4),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          border: Border.fromBorderSide(theme.cardBorderSide),
        ),
        child: mapContent,
      ),
    );
  }

  Widget _buildSpeedPill({
    required String speedText,
    required String unitText,
    required Color speedColor,
    required HudTheme theme,
  }) {
    final pillBg = theme.isDarkMode
        ? const Color(0xFF0D1016).withValues(alpha: 0.92)
        : Colors.white.withValues(alpha: 0.94);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
      decoration: BoxDecoration(
        color: pillBg,
        borderRadius: BorderRadius.circular(HudTheme.cardRadius),
        border: Border.fromBorderSide(theme.cardBorderSide),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.28),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          Text(
            speedText,
            style: theme
                .getSpeedTextStyle(
                  fontSize: 50,
                  color: speedColor,
                )
                .copyWith(height: 1.0, letterSpacing: 0.5),
          ),
          const SizedBox(width: 8),
          Text(
            unitText,
            style: theme.getTelemetryTextStyle(
              fontSize: 12,
              color: theme.textColor.withValues(alpha: 0.8),
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMapControlButton({
    required IconData icon,
    required String tooltip,
    required bool isActive,
    required HudTheme theme,
    required VoidCallback onTap,
    bool highlightAccent = false,
  }) {
    final bg = highlightAccent
        ? theme.speedNormal
        : (theme.isDarkMode
            ? const Color(0xFF0D1016).withValues(alpha: 0.90)
            : Colors.white.withValues(alpha: 0.94));
    final fg = highlightAccent
        ? (ThemeData.estimateBrightnessForColor(theme.speedNormal) ==
                Brightness.dark
            ? Colors.white
            : Colors.black)
        : (isActive ? theme.speedNormal : theme.textColor);

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(HudTheme.cardRadius),
          child: Ink(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(HudTheme.cardRadius),
              border: highlightAccent || isActive
                  ? Border.all(
                      color: theme.speedNormal.withValues(alpha: 0.55),
                      width: 0.9,
                    )
                  : Border.fromBorderSide(theme.cardBorderSide),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.22),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, size: 19, color: fg),
          ),
        ),
      ),
    );
  }
}
