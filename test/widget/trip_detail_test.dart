import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/data/models/trip_record.dart';
import 'package:odo_hud/models/route_point.dart';
import 'package:odo_hud/ui/screens/trip_detail_screen.dart';

void main() {
  group('TripDetailScreen Tests', () {
    testWidgets('renders all trip details and events correctly',
        (tester) async {
      final now = DateTime(2026, 10, 5, 8, 30);
      final trip = TripRecord()
        ..id = 1
        ..title = 'Morning Canyon Ride'
        ..startTime = now
        ..endTime = now.add(const Duration(minutes: 45))
        ..distanceKm = 24.5
        ..durationSeconds = 2700 // 45 min
        ..movingDurationSeconds = 2400 // 40 min
        ..pauseDurationSeconds = 300 // 5 min
        ..avgSpeedKmh = 36.75
        ..topSpeedKmh = 64.2
        ..isCompleted = true;

      trip.events = [
        TripEvent(
          type: 'start',
          timestamp: now,
          distanceKm: 0.0,
          speedKmh: 0.0,
        ),
        TripEvent(
          type: 'pause',
          timestamp: now.add(const Duration(minutes: 20)),
          distanceKm: 12.0,
          speedKmh: 0.0,
        ),
        TripEvent(
          type: 'resume',
          timestamp: now.add(const Duration(minutes: 25)),
          distanceKm: 12.0,
          speedKmh: 20.0,
        ),
        TripEvent(
          type: 'stop',
          timestamp: now.add(const Duration(minutes: 45)),
          distanceKm: 24.5,
          speedKmh: 0.0,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: TripDetailScreen(trip: trip),
          ),
        ),
      );

      // 1. Verify Header
      expect(find.text('Morning Canyon Ride'), findsOneWidget);
      expect(find.text('Ride Details'), findsOneWidget);

      // 2. Verify Primary Stats
      expect(find.text('24.50'), findsOneWidget); // Distance
      expect(find.text('00:40:00'), findsOneWidget); // Moving Time
      expect(find.text('36.8'), findsOneWidget); // Avg Speed
      expect(find.text('64.2'), findsOneWidget); // Peak Speed

      // 3. Verify Tempo & Rest Breakdown
      expect(find.text('RIDE TEMPO & REST TIME'), findsOneWidget);
      expect(find.textContaining('In Motion: 00:40:00'), findsOneWidget);
      expect(find.textContaining('Stopped / Idle: 00:05:00'), findsOneWidget);

      // 4. Verify Route Fallback & Scroll to Journey Timeline Events
      expect(find.text('No GPS Route Path Recorded'), findsOneWidget);

      await tester.scrollUntilVisible(
        find.text('Ride Finished & Saved'),
        200.0,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(find.text('JOURNEY TIMELINE & EVENTS'), findsOneWidget);
      expect(find.text('Ride Started'), findsOneWidget);
      expect(find.text('Ride Paused / Rest Stop'), findsOneWidget);
      expect(find.text('Ride Resumed'), findsOneWidget);
      expect(find.text('Ride Finished & Saved'), findsOneWidget);
    });

    testWidgets('renders interactive route map card when GPS route points exist',
        (tester) async {
      final now = DateTime(2026, 10, 5, 8, 30);
      final trip = TripRecord()
        ..id = 2
        ..title = 'Highway Sprint'
        ..startTime = now
        ..endTime = now.add(const Duration(minutes: 15))
        ..distanceKm = 18.2
        ..durationSeconds = 900
        ..movingDurationSeconds = 900
        ..avgSpeedKmh = 72.8
        ..topSpeedKmh = 115.0
        ..isCompleted = true;

      trip.routePoints = [
        RoutePoint(
          latitude: 37.7749,
          longitude: -122.4194,
          speedKmh: 65.0,
          timestampMs: now.millisecondsSinceEpoch,
        ),
        RoutePoint(
          latitude: 37.7850,
          longitude: -122.4094,
          speedKmh: 112.0,
          timestampMs: now.add(const Duration(minutes: 5)).millisecondsSinceEpoch,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: TripDetailScreen(
              trip: trip,
              mapBuilderOverride: (_) => Container(
                key: const Key('mock_detail_route_map'),
                color: Colors.black,
              ),
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('mock_detail_route_map')), findsOneWidget);
      expect(find.text('ROUTE PATH'), findsOneWidget);
      expect(find.byIcon(Icons.open_in_full_rounded), findsOneWidget);
      expect(find.text('Normal'), findsOneWidget);
      expect(find.text('Warn'), findsOneWidget);
      expect(find.text('High'), findsOneWidget);
    });
  });
}
