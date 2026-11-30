import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/core/utils/route_point_filter.dart';
import 'package:odo_hud/models/route_point.dart';

void main() {
  group('RoutePointFilter Tests', () {
    const warn = 100.0;
    const crit = 130.0;

    test('rejects invalid (0,0) coordinates and poor GPS accuracy (> 20m)', () {
      final zeroDecision = RoutePointFilter.evaluate(
        latitude: 0.0,
        longitude: 0.0,
        speedKmh: 40.0,
        accuracyMeters: 5.0,
        timestampMs: 1000,
        currentSegmentIndex: 0,
        lastPoint: null,
        warningThresholdKmh: warn,
        criticalThresholdKmh: crit,
      );
      expect(zeroDecision.shouldRecord, isFalse);

      final poorAccDecision = RoutePointFilter.evaluate(
        latitude: 37.7749,
        longitude: -122.4194,
        speedKmh: 40.0,
        accuracyMeters: 35.0,
        timestampMs: 1000,
        currentSegmentIndex: 0,
        lastPoint: null,
        warningThresholdKmh: warn,
        criticalThresholdKmh: crit,
      );
      expect(poorAccDecision.shouldRecord, isFalse);
    });

    test('accepts the first valid GPS point immediately', () {
      final decision = RoutePointFilter.evaluate(
        latitude: 37.7749,
        longitude: -122.4194,
        speedKmh: 0.0,
        accuracyMeters: 6.0,
        timestampMs: 1000,
        currentSegmentIndex: 0,
        lastPoint: null,
        warningThresholdKmh: warn,
        criticalThresholdKmh: crit,
      );
      expect(decision.shouldRecord, isTrue);
      expect(decision.segmentIndex, 0);
    });

    test('filters out points closer than 5m when stationary or unchanged', () {
      const last = RoutePoint(
        latitude: 37.774900,
        longitude: -122.419400,
        speedKmh: 0.0,
        timestampMs: 1000,
        segmentIndex: 0,
      );

      // ~1 meter north
      final decision = RoutePointFilter.evaluate(
        latitude: 37.774910,
        longitude: -122.419400,
        speedKmh: 0.0,
        accuracyMeters: 5.0,
        timestampMs: 2000,
        currentSegmentIndex: 0,
        lastPoint: last,
        warningThresholdKmh: warn,
        criticalThresholdKmh: crit,
      );
      expect(decision.shouldRecord, isFalse);
    });

    test('records point once distance >= 5m', () {
      const last = RoutePoint(
        latitude: 37.774900,
        longitude: -122.419400,
        speedKmh: 50.0,
        timestampMs: 1000,
        segmentIndex: 0,
      );

      // ~11 meters north
      final decision = RoutePointFilter.evaluate(
        latitude: 37.775000,
        longitude: -122.419400,
        speedKmh: 50.0,
        accuracyMeters: 5.0,
        timestampMs: 2000,
        currentSegmentIndex: 0,
        lastPoint: last,
        warningThresholdKmh: warn,
        criticalThresholdKmh: crit,
      );
      expect(decision.shouldRecord, isTrue);
      expect(decision.segmentIndex, 0);
    });

    test('increments segmentIndex after GPS gap > 15 seconds', () {
      const last = RoutePoint(
        latitude: 37.774900,
        longitude: -122.419400,
        speedKmh: 60.0,
        timestampMs: 1000,
        segmentIndex: 0,
      );

      final decision = RoutePointFilter.evaluate(
        latitude: 37.776000,
        longitude: -122.419400,
        speedKmh: 60.0,
        accuracyMeters: 8.0,
        timestampMs: 20000, // 19s gap
        currentSegmentIndex: 0,
        lastPoint: last,
        warningThresholdKmh: warn,
        criticalThresholdKmh: crit,
      );
      expect(decision.shouldRecord, isTrue);
      expect(decision.segmentIndex, 1);
    });

    test('records immediately on speed tier transition when moving', () {
      const last = RoutePoint(
        latitude: 37.774900,
        longitude: -122.419400,
        speedKmh: 95.0, // normal
        timestampMs: 1000,
        segmentIndex: 0,
      );

      // ~2.2m north, crossed warning threshold (105 km/h)
      final decision = RoutePointFilter.evaluate(
        latitude: 37.774920,
        longitude: -122.419400,
        speedKmh: 105.0,
        accuracyMeters: 5.0,
        timestampMs: 1500,
        currentSegmentIndex: 0,
        lastPoint: last,
        warningThresholdKmh: warn,
        criticalThresholdKmh: crit,
      );
      expect(decision.shouldRecord, isTrue);
    });
  });
}
