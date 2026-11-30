import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/map_styles.dart';
import '../../../core/theme/hud_theme.dart';
import '../../../core/utils/route_polyline_builder.dart';
import '../../../models/telemetry_state.dart';
import '../../../providers/telemetry_provider.dart';

/// 4th Speedometer Skin: Live Google Maps Navigation View.
///
/// Renders an AMOLED Dark / Light styled Google Map with real-time speed-colored
/// route polylines, a floating high-contrast speed pill, and 44×44 tactile map
/// controls (3D Heading-Up / 2D North-Up, Map Layer, and Auto-Follow Recenter).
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

  GoogleMapController? _mapController;
  bool _isAutoFollowing = true;
  bool _isHeadingUp = true;
  bool _isSatellite = false;
  bool _isProgrammaticMove = false;
  Timer? _programmaticResetTimer;

  // Memoized polylines to avoid recomputation on unrelated ticks
  Set<Polyline> _cachedPolylines = const {};
  int _lastRouteRevision = -1;
  int _lastThemeSignature = -1;

  double _lastCameraLat = 0.0;
  double _lastCameraLng = 0.0;
  double _lastCameraHeading = 0.0;

  @override
  void dispose() {
    _programmaticResetTimer?.cancel();
    _mapController?.dispose();
    super.dispose();
  }

  int _computeThemeSignature(HudTheme theme) {
    return Object.hash(
      theme.isDarkMode,
      theme.speedNormal.toARGB32(),
      theme.speedWarning.toARGB32(),
      theme.speedCritical.toARGB32(),
      theme.warningThresholdKmh,
      theme.criticalThresholdKmh,
    );
  }

  void _syncPolylines(TelemetryState telemetry, HudTheme theme) {
    final themeSig = _computeThemeSignature(theme);
    if (telemetry.routeRevision == _lastRouteRevision &&
        themeSig == _lastThemeSignature) {
      return;
    }
    _lastRouteRevision = telemetry.routeRevision;
    _lastThemeSignature = themeSig;
    _cachedPolylines = RoutePolylineBuilder.buildPolylines(
      points: telemetry.activeRoutePoints,
      theme: theme,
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

  Future<void> _animateCameraToUser(
    double lat,
    double lng,
    double heading, {
    bool force = false,
  }) async {
    final controller = _mapController;
    if (controller == null) return;
    if (lat == 0.0 && lng == 0.0) return;

    if (!force &&
        (lat - _lastCameraLat).abs() < 0.00001 &&
        (lng - _lastCameraLng).abs() < 0.00001 &&
        (!_isHeadingUp || (heading - _lastCameraHeading).abs() < 2.0)) {
      return;
    }

    _lastCameraLat = lat;
    _lastCameraLng = lng;
    _lastCameraHeading = heading;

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
            zoom: _isHeadingUp ? 17.2 : 16.2,
            tilt: _isHeadingUp ? 45.0 : 0.0,
            bearing: _isHeadingUp ? heading : 0.0,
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
        force: true,
      );
    }
  }

  void _toggleHeadingMode(TelemetryState telemetry) {
    HapticFeedback.selectionClick();
    setState(() {
      _isHeadingUp = !_isHeadingUp;
      _isAutoFollowing = true;
    });
    if (telemetry.latitude != 0.0 || telemetry.longitude != 0.0) {
      _animateCameraToUser(
        telemetry.latitude,
        telemetry.longitude,
        telemetry.headingDegrees,
        force: true,
      );
    }
  }

  void _toggleMapLayer() {
    HapticFeedback.selectionClick();
    setState(() {
      _isSatellite = !_isSatellite;
    });
  }

  @override
  Widget build(BuildContext context) {
    final telemetry = ref.watch(telemetryProvider);
    final theme = widget.theme;

    _syncPolylines(telemetry, theme);

    // Follow GPS updates smoothly when auto-follow is engaged
    if (_isAutoFollowing &&
        telemetry.isGpsLocked &&
        (telemetry.latitude != 0.0 || telemetry.longitude != 0.0)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _isAutoFollowing) {
          _animateCameraToUser(
            telemetry.latitude,
            telemetry.longitude,
            telemetry.headingDegrees,
          );
        }
      });
    }

    final hasValidCoords =
        telemetry.latitude != 0.0 || telemetry.longitude != 0.0;
    final initialTarget = hasValidCoords
        ? LatLng(telemetry.latitude, telemetry.longitude)
        : _fallbackCenter;
    final mapStyle = _isSatellite
        ? null
        : (theme.isDarkMode ? MapStyles.amoledDark : MapStyles.cleanLight);

    final speedColor = theme.getSpeedColor(widget.speedKmh);
    final speedText = widget.currentSpeed.round().toString();
    final unitText = widget.isMetric ? 'KM/H' : 'MPH';

    // Counter-mirror native GoogleMap when HUD Mirror Mode is active so street
    // labels remain readable and platform views render cleanly.
    Widget mapContent = ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Stack(
        children: [
          Positioned.fill(
            child: widget.mapBuilderOverride != null
                ? widget.mapBuilderOverride!(context)
                : GoogleMap(
                    initialCameraPosition: CameraPosition(
                      target: initialTarget,
                      zoom: hasValidCoords ? 17.0 : 2.0,
                      tilt: _isHeadingUp ? 45.0 : 0.0,
                      bearing: _isHeadingUp ? telemetry.headingDegrees : 0.0,
                    ),
                    style: mapStyle,
                    mapType: _isSatellite ? MapType.hybrid : MapType.normal,
                    myLocationEnabled: true,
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

          // Waiting for GPS overlay chip (when no fix yet)
          if (!hasValidCoords)
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: theme.cardBackgroundColor.withValues(alpha: 0.92),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: theme.cardBorderColor),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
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
                  ],
                ),
              ),
            ),

          // Top-Left: High-contrast Floating Speed Pill
          Positioned(
            top: 10,
            left: 10,
            child: _buildSpeedPill(
              speedText: speedText,
              unitText: unitText,
              speedColor: speedColor,
              isRecording: telemetry.isRecordingTrip,
              isPaused: telemetry.isTripPaused,
              theme: theme,
            ),
          ),

          // Top-Right: Floating Map Controls (44×44 touch targets, 8dp rhythm)
          Positioned(
            top: 10,
            right: 10,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _buildMapControlButton(
                  icon: _isHeadingUp
                      ? Icons.navigation_rounded
                      : Icons.explore_outlined,
                  tooltip: _isHeadingUp
                      ? '3D Heading-Up (Tap for North-Up)'
                      : '2D North-Up (Tap for Heading-Up)',
                  isActive: _isHeadingUp,
                  theme: theme,
                  onTap: () => _toggleHeadingMode(telemetry),
                ),
                const SizedBox(height: 8),
                _buildMapControlButton(
                  icon: _isSatellite
                      ? Icons.satellite_alt_rounded
                      : Icons.layers_outlined,
                  tooltip: _isSatellite
                      ? 'Satellite View (Tap for Standard)'
                      : 'Standard Map (Tap for Satellite)',
                  isActive: _isSatellite,
                  theme: theme,
                  onTap: _toggleMapLayer,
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
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: theme.cardBorderColor.withValues(alpha: 0.7),
            width: 1.2,
          ),
        ),
        child: mapContent,
      ),
    );
  }

  Widget _buildSpeedPill({
    required String speedText,
    required String unitText,
    required Color speedColor,
    required bool isRecording,
    required bool isPaused,
    required HudTheme theme,
  }) {
    final pillBg = theme.isDarkMode
        ? const Color(0xFF0D1016).withValues(alpha: 0.92)
        : Colors.white.withValues(alpha: 0.94);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: pillBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: speedColor.withValues(alpha: 0.45),
          width: 1.4,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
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
                  fontSize: 34,
                  color: speedColor,
                )
                .copyWith(height: 1.0, letterSpacing: 0.5),
          ),
          const SizedBox(width: 6),
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                unitText,
                style: theme.getTelemetryTextStyle(
                  fontSize: 10,
                  color: theme.textColor.withValues(alpha: 0.8),
                  fontWeight: FontWeight.w800,
                ),
              ),
              if (isRecording) ...[
                const SizedBox(height: 2),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isPaused
                            ? AppColors.warningAmber
                            : AppColors.criticalRed,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isPaused ? 'PAUSED' : 'REC',
                      style: TextStyle(
                        fontSize: 8.5,
                        fontWeight: FontWeight.w800,
                        color: isPaused
                            ? AppColors.warningAmber
                            : AppColors.criticalRed,
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ],
            ],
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
    final borderColor = highlightAccent || isActive
        ? theme.speedNormal.withValues(alpha: 0.65)
        : theme.cardBorderColor;

    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: bg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: borderColor, width: 1.2),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.28),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Icon(icon, size: 20, color: fg),
          ),
        ),
      ),
    );
  }
}
