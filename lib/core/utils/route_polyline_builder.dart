import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import '../../models/route_point.dart';
import '../theme/hud_theme.dart';

enum SpeedTier { normal, warning, critical }

/// Builds speed-colored, gap-aware Google Maps [Polyline] sets and camera
/// [LatLngBounds] from a recorded list of [RoutePoint]s.
class RoutePolylineBuilder {
  RoutePolylineBuilder._();

  static SpeedTier tierForSpeed(double speedKmh, HudTheme theme) {
    if (speedKmh >= theme.criticalThresholdKmh) {
      return SpeedTier.critical;
    } else if (speedKmh >= theme.warningThresholdKmh) {
      return SpeedTier.warning;
    }
    return SpeedTier.normal;
  }

  static Color colorForTier(
    SpeedTier tier,
    HudTheme theme, {
    bool? isLightMap,
  }) {
    switch (tier) {
      case SpeedTier.critical:
        return theme.speedCritical;
      case SpeedTier.warning:
        return theme.speedWarning;
      case SpeedTier.normal:
        final lightSurface = isLightMap ?? !theme.isDarkMode;
        // Ensure white speedNormal remains clearly visible on light maps
        if (lightSurface && theme.speedNormal.computeLuminance() > 0.78) {
          return const Color(0xFF028AC4);
        }
        return theme.speedNormal;
    }
  }

  /// Groups contiguous route points sharing the same `(segmentIndex, SpeedTier)`
  /// into minimal [Polyline] objects with 1-point overlap at tier boundaries
  /// for seamless continuous rendering at 60fps.
  static Set<Polyline> buildPolylines({
    required List<RoutePoint> points,
    required HudTheme theme,
    bool? isLightMap,
    int width = 6,
    String idPrefix = 'route',
  }) {
    if (points.length < 2) return const {};

    final Set<Polyline> polylines = {};
    int polylineCounter = 0;

    List<LatLng> currentCoords = [
      LatLng(points.first.latitude, points.first.longitude),
    ];
    int currentSegment = points.first.segmentIndex;
    SpeedTier currentTier = tierForSpeed(points.first.speedKmh, theme);

    void flushPolyline() {
      if (currentCoords.length >= 2) {
        polylines.add(
          Polyline(
            polylineId: PolylineId('${idPrefix}_${polylineCounter++}'),
            points: List<LatLng>.unmodifiable(currentCoords),
            color: colorForTier(currentTier, theme, isLightMap: isLightMap),
            width: width,
            startCap: Cap.roundCap,
            endCap: Cap.roundCap,
            jointType: JointType.round,
          ),
        );
      }
    }

    for (int i = 1; i < points.length; i++) {
      final point = points[i];
      final coord = LatLng(point.latitude, point.longitude);
      final tier = tierForSpeed(point.speedKmh, theme);

      if (point.segmentIndex != currentSegment) {
        // Hard break (pause/resume or GPS dropout): do not connect across gap
        flushPolyline();
        currentCoords = [coord];
        currentSegment = point.segmentIndex;
        currentTier = tier;
      } else if (tier != currentTier) {
        // Speed tier changed: include this vertex to close the prior segment
        // seamlessly, then start the new tier from the exact same vertex
        currentCoords.add(coord);
        flushPolyline();
        currentCoords = [coord];
        currentTier = tier;
      } else {
        currentCoords.add(coord);
      }
    }

    flushPolyline();
    return polylines;
  }

  /// Computes a [LatLngBounds] encompassing all [points], expanding tiny
  /// single-spot routes to a minimum visible span so camera fitting never fails.
  static LatLngBounds? computeBounds(List<RoutePoint> points) {
    if (points.isEmpty) return null;

    double minLat = points.first.latitude;
    double maxLat = points.first.latitude;
    double minLng = points.first.longitude;
    double maxLng = points.first.longitude;

    for (final p in points) {
      minLat = math.min(minLat, p.latitude);
      maxLat = math.max(maxLat, p.latitude);
      minLng = math.min(minLng, p.longitude);
      maxLng = math.max(maxLng, p.longitude);
    }

    // Guarantee a minimum span (~110m) so GoogleMap.newLatLngBounds stays valid
    const minSpan = 0.001;
    if ((maxLat - minLat) < minSpan) {
      final midLat = (minLat + maxLat) / 2;
      minLat = midLat - minSpan / 2;
      maxLat = midLat + minSpan / 2;
    }
    if ((maxLng - minLng) < minSpan) {
      final midLng = (minLng + maxLng) / 2;
      minLng = midLng - minSpan / 2;
      maxLng = midLng + minSpan / 2;
    }

    return LatLngBounds(
      southwest: LatLng(minLat, minLng),
      northeast: LatLng(maxLat, maxLng),
    );
  }
}
