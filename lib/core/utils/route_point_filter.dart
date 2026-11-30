import 'dart:math' as math;
import '../../models/route_point.dart';
import '../constants/app_constants.dart';

/// Result returned by [RoutePointFilter.evaluate] indicating whether a GPS
/// update should be appended to the active route and which segment index to use.
class RouteFilterDecision {
  final bool shouldRecord;
  final int segmentIndex;

  const RouteFilterDecision({
    required this.shouldRecord,
    required this.segmentIndex,
  });
}

/// Pure, testable GPS breadcrumb sampler that keeps recorded routes smooth,
/// accurate, and storage-efficient.
class RoutePointFilter {
  RoutePointFilter._();

  /// Minimum distance between consecutive stored breadcrumbs (meters).
  static const double minDistanceMeters = 5.0;

  /// Fallback time interval while moving to capture gradual curves (ms).
  static const int minMovingIntervalMs = 3000;

  /// Gap threshold (ms) after which a new polyline segment starts to prevent
  /// straight-line teleport artifacts after signal loss or tunnel exits.
  static const int maxSegmentGapMs = 15000;

  /// Evaluates whether a new GPS fix should be appended to the active route.
  static RouteFilterDecision evaluate({
    required double latitude,
    required double longitude,
    required double speedKmh,
    required double accuracyMeters,
    required int timestampMs,
    required int currentSegmentIndex,
    required RoutePoint? lastPoint,
    required double warningThresholdKmh,
    required double criticalThresholdKmh,
  }) {
    // Reject invalid coordinates or poor GPS accuracy
    if ((latitude == 0.0 && longitude == 0.0) ||
        latitude.abs() > 90.0 ||
        longitude.abs() > 180.0) {
      return RouteFilterDecision(
        shouldRecord: false,
        segmentIndex: currentSegmentIndex,
      );
    }

    if (accuracyMeters <= 0 ||
        accuracyMeters > AppConstants.maxAcceptableGpsAccuracyMeters) {
      return RouteFilterDecision(
        shouldRecord: false,
        segmentIndex: currentSegmentIndex,
      );
    }

    // Always capture the very first valid breadcrumb of a trip or segment
    if (lastPoint == null) {
      return RouteFilterDecision(
        shouldRecord: true,
        segmentIndex: currentSegmentIndex,
      );
    }

    final elapsedMs = timestampMs - lastPoint.timestampMs;
    if (elapsedMs < 0) {
      return RouteFilterDecision(
        shouldRecord: false,
        segmentIndex: currentSegmentIndex,
      );
    }

    // Start a fresh segment if caller already advanced segmentIndex (e.g. resume)
    if (currentSegmentIndex > lastPoint.segmentIndex) {
      return RouteFilterDecision(
        shouldRecord: true,
        segmentIndex: currentSegmentIndex,
      );
    }

    // Detect long GPS dropout gaps and break the polyline cleanly
    int nextSegment = currentSegmentIndex;
    if (elapsedMs > maxSegmentGapMs) {
      nextSegment = currentSegmentIndex + 1;
      return RouteFilterDecision(
        shouldRecord: true,
        segmentIndex: nextSegment,
      );
    }

    final distanceMeters = haversineMeters(
      lastPoint.latitude,
      lastPoint.longitude,
      latitude,
      longitude,
    );

    // Reject implausible GPS spikes (> 150 m/s)
    if (elapsedMs > 0) {
      final maxPlausible = (150.0 * (elapsedMs / 1000.0)).clamp(15.0, 250.0);
      if (distanceMeters > maxPlausible) {
        return RouteFilterDecision(
          shouldRecord: false,
          segmentIndex: currentSegmentIndex,
        );
      }
    }

    // Record immediately if distance threshold met
    if (distanceMeters >= minDistanceMeters) {
      return RouteFilterDecision(
        shouldRecord: true,
        segmentIndex: nextSegment,
      );
    }

    // Record if moving and speed tier transitioned (keeps color boundaries crisp)
    final isMoving = speedKmh >= AppConstants.minMovingSpeedKmh;
    if (isMoving) {
      final prevTier = _speedTier(
        lastPoint.speedKmh,
        warningThresholdKmh,
        criticalThresholdKmh,
      );
      final curTier = _speedTier(
        speedKmh,
        warningThresholdKmh,
        criticalThresholdKmh,
      );
      if (curTier != prevTier && distanceMeters >= 1.5) {
        return RouteFilterDecision(
          shouldRecord: true,
          segmentIndex: nextSegment,
        );
      }

      if (elapsedMs >= minMovingIntervalMs && distanceMeters >= 1.5) {
        return RouteFilterDecision(
          shouldRecord: true,
          segmentIndex: nextSegment,
        );
      }
    }

    return RouteFilterDecision(
      shouldRecord: false,
      segmentIndex: currentSegmentIndex,
    );
  }

  static int _speedTier(double speedKmh, double warn, double crit) {
    if (speedKmh >= crit) return 2;
    if (speedKmh >= warn) return 1;
    return 0;
  }

  /// Haversine great-circle distance in meters between two WGS-84 coordinates.
  static double haversineMeters(
    double lat1,
    double lon1,
    double lat2,
    double lon2,
  ) {
    const earthRadiusMeters = 6371000.0;
    final dLat = _degToRad(lat2 - lat1);
    final dLon = _degToRad(lon2 - lon1);
    final a = math.sin(dLat / 2) * math.sin(dLat / 2) +
        math.cos(_degToRad(lat1)) *
            math.cos(_degToRad(lat2)) *
            math.sin(dLon / 2) *
            math.sin(dLon / 2);
    final c = 2 * math.atan2(math.sqrt(a), math.sqrt(1 - a));
    return earthRadiusMeters * c;
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
