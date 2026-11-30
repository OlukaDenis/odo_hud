import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/data/models/trip_record.dart';
import 'package:odo_hud/models/route_point.dart';

void main() {
  group('TripRecord Route Serialization Tests', () {
    test('round-trips RoutePoint list via compact JSON', () {
      final trip = TripRecord()
        ..startTime = DateTime(2026, 11, 30, 12, 0)
        ..title = 'Coastal Loop';

      const original = [
        RoutePoint(
          latitude: 37.774912,
          longitude: -122.419416,
          speedKmh: 42.5,
          timestampMs: 1700000000000,
          segmentIndex: 0,
        ),
        RoutePoint(
          latitude: 37.775500,
          longitude: -122.418900,
          speedKmh: 112.3,
          timestampMs: 1700000010000,
          segmentIndex: 1,
        ),
      ];

      trip.routePoints = original;
      expect(trip.routePointsJson, isNotNull);
      expect(trip.routePointsJson, isNotEmpty);

      final decoded = trip.routePoints;
      expect(decoded.length, 2);
      expect(decoded[0].latitude, closeTo(37.774912, 0.000001));
      expect(decoded[0].longitude, closeTo(-122.419416, 0.000001));
      expect(decoded[0].speedKmh, closeTo(42.5, 0.1));
      expect(decoded[0].segmentIndex, 0);
      expect(decoded[1].segmentIndex, 1);
    });

    test('handles null or empty routePointsJson gracefully for legacy rides', () {
      final legacyTrip = TripRecord()
        ..startTime = DateTime(2026, 1, 1)
        ..routePointsJson = null;

      expect(legacyTrip.routePoints, isEmpty);

      legacyTrip.routePoints = const [];
      expect(legacyTrip.routePointsJson, isNull);
      expect(legacyTrip.routePoints, isEmpty);
    });
  });
}
