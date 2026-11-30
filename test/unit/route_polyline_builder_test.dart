import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/core/theme/hud_theme.dart';
import 'package:odo_hud/core/utils/route_polyline_builder.dart';
import 'package:odo_hud/data/models/theme_config_record.dart';
import 'package:odo_hud/models/route_point.dart';

void main() {
  group('RoutePolylineBuilder Tests', () {
    HudTheme buildDarkTheme() {
      final config = ThemeConfigRecord()
        ..id = 1
        ..backgroundColorValue = 0xFF000000
        ..speedColorNormal = 0xFF00E5FF
        ..speedColorWarning = 0xFFFFB800
        ..speedColorCritical = 0xFFFF3B30
        ..warningThresholdKmh = 100.0
        ..criticalThresholdKmh = 130.0;
      return HudTheme(config);
    }

    test('returns empty set for fewer than 2 points', () {
      final theme = buildDarkTheme();
      expect(
        RoutePolylineBuilder.buildPolylines(points: const [], theme: theme),
        isEmpty,
      );
      expect(
        RoutePolylineBuilder.buildPolylines(
          points: const [
            RoutePoint(
              latitude: 37.7749,
              longitude: -122.4194,
              speedKmh: 50,
              timestampMs: 1000,
            ),
          ],
          theme: theme,
        ),
        isEmpty,
      );
    });

    test('groups speed tiers with 1-point overlap for seamless continuity', () {
      final theme = buildDarkTheme();
      const points = [
        RoutePoint(latitude: 1.000, longitude: 1.000, speedKmh: 60, timestampMs: 1000),
        RoutePoint(latitude: 1.001, longitude: 1.000, speedKmh: 80, timestampMs: 2000),
        RoutePoint(latitude: 1.002, longitude: 1.000, speedKmh: 110, timestampMs: 3000),
        RoutePoint(latitude: 1.003, longitude: 1.000, speedKmh: 115, timestampMs: 4000),
        RoutePoint(latitude: 1.004, longitude: 1.000, speedKmh: 140, timestampMs: 5000),
        RoutePoint(latitude: 1.005, longitude: 1.000, speedKmh: 145, timestampMs: 6000),
      ];

      final polylines = RoutePolylineBuilder.buildPolylines(
        points: points,
        theme: theme,
      ).toList();

      expect(polylines.length, 3);
      expect(polylines[0].color, theme.speedNormal);
      expect(polylines[1].color, theme.speedWarning);
      expect(polylines[2].color, theme.speedCritical);

      // Verify 1-point overlap between consecutive speed tiers
      expect(polylines[0].points.last, polylines[1].points.first);
      expect(polylines[1].points.last, polylines[2].points.first);
    });

    test('breaks polyline cleanly across segmentIndex changes (pause/resume)', () {
      final theme = buildDarkTheme();
      const points = [
        RoutePoint(latitude: 1.000, longitude: 1.000, speedKmh: 50, timestampMs: 1000, segmentIndex: 0),
        RoutePoint(latitude: 1.001, longitude: 1.000, speedKmh: 55, timestampMs: 2000, segmentIndex: 0),
        // Resumed 2km away on segment 1
        RoutePoint(latitude: 1.020, longitude: 1.000, speedKmh: 60, timestampMs: 60000, segmentIndex: 1),
        RoutePoint(latitude: 1.021, longitude: 1.000, speedKmh: 65, timestampMs: 61000, segmentIndex: 1),
      ];

      final polylines = RoutePolylineBuilder.buildPolylines(
        points: points,
        theme: theme,
      ).toList();

      expect(polylines.length, 2);
      // Must NOT connect segment 0 end to segment 1 start
      expect(polylines[0].points.last.latitude, closeTo(1.001, 0.0001));
      expect(polylines[1].points.first.latitude, closeTo(1.020, 0.0001));
    });

    test('computeBounds expands single point to safe minimum span', () {
      const single = [
        RoutePoint(latitude: 37.7749, longitude: -122.4194, speedKmh: 0, timestampMs: 1000),
      ];
      final bounds = RoutePolylineBuilder.computeBounds(single);
      expect(bounds, isNotNull);
      expect(bounds!.northeast.latitude, greaterThan(bounds.southwest.latitude));
      expect(bounds.northeast.longitude, greaterThan(bounds.southwest.longitude));
    });
  });
}
