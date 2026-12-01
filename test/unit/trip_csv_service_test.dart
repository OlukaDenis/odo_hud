import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/data/models/trip_record.dart';
import 'package:odo_hud/models/ride_mode.dart';
import 'package:odo_hud/models/route_point.dart';
import 'package:odo_hud/services/trip_csv_service.dart';

void main() {
  group('TripCsvService Lossless Export & Import Tests', () {
    test('round-trips trips with commas, quotes, rideMode, event addresses, and route points', () {
      final start = DateTime(2026, 12, 1, 8, 30, 0);
      final end = DateTime(2026, 12, 1, 9, 15, 0);

      final original = TripRecord()
        ..title = 'Morning "Express", Highway Run'
        ..rideMode = 'motorbike'
        ..startTime = start
        ..endTime = end
        ..distanceKm = 34.5678
        ..durationSeconds = 2700
        ..movingDurationSeconds = 2400
        ..pauseDurationSeconds = 300
        ..avgSpeedKmh = 51.85
        ..topSpeedKmh = 128.40
        ..isCompleted = true;

      original.events = [
        TripEvent(
          type: 'start',
          timestamp: start,
          distanceKm: 0.0,
          latitude: -1.2921,
          longitude: 36.8219,
          address: 'Kenyatta Ave, Nairobi',
        ),
        TripEvent(
          type: 'stop',
          timestamp: end,
          distanceKm: 34.5678,
          latitude: -1.1748,
          longitude: 36.9355,
          address: 'Thika Rd, Ruiru',
        ),
      ];

      original.routePoints = [
        RoutePoint(
          latitude: -1.2921,
          longitude: 36.8219,
          speedKmh: 45.0,
          timestampMs: start.millisecondsSinceEpoch,
        ),
        RoutePoint(
          latitude: -1.1748,
          longitude: 36.9355,
          speedKmh: 118.5,
          timestampMs: end.millisecondsSinceEpoch,
        ),
      ];

      final csv = TripCsvService.encodeTripsToCsv([original]);
      expect(csv, contains('Kenyatta Ave, Nairobi'));
      expect(csv, contains('Thika Rd, Ruiru'));

      final parsed = TripCsvService.parseTripsFromCsv(csv);
      expect(parsed.length, 1);

      final restored = parsed.first;
      expect(restored.title, 'Morning "Express", Highway Run');
      expect(restored.resolvedRideMode, RideMode.motorbike);
      expect(restored.startTime, start);
      expect(restored.endTime, end);
      expect(restored.distanceKm, closeTo(34.5678, 0.0001));
      expect(restored.movingDurationSeconds, 2400);
      expect(restored.pauseDurationSeconds, 300);
      expect(restored.avgSpeedKmh, closeTo(51.85, 0.01));
      expect(restored.topSpeedKmh, closeTo(128.40, 0.01));

      expect(restored.events.length, 2);
      expect(restored.events.first.address, 'Kenyatta Ave, Nairobi');
      expect(restored.events.last.address, 'Thika Rd, Ruiru');
      expect(restored.routePoints.length, 2);
      expect(restored.routePoints.last.speedKmh, closeTo(118.5, 0.1));
    });
  });
}
