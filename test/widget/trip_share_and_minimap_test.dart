import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/core/theme/hud_theme.dart';
import 'package:odo_hud/data/models/theme_config_record.dart';
import 'package:odo_hud/data/models/trip_record.dart';
import 'package:odo_hud/models/route_point.dart';
import 'package:odo_hud/ui/screens/trip_share_screen.dart';
import 'package:odo_hud/ui/widgets/minimal_route_map_preview.dart';
import 'package:odo_hud/ui/widgets/minimal_trip_card.dart';
import 'package:odo_hud/ui/widgets/top_status_bar.dart';
import 'package:odo_hud/ui/widgets/trip_speed_chart_card.dart';

void main() {
  final testTheme = HudTheme(ThemeConfigRecord()..id = 1);

  TripRecord buildSampleTrip({bool withRoute = true}) {
    final now = DateTime(2026, 10, 5, 8, 30);
    final trip = TripRecord()
      ..id = 1
      ..title = 'Coastal Highway Run'
      ..rideMode = 'motorbike'
      ..startTime = now
      ..endTime = now.add(const Duration(minutes: 20))
      ..distanceKm = 22.4
      ..durationSeconds = 1200
      ..movingDurationSeconds = 1140
      ..avgSpeedKmh = 70.7
      ..topSpeedKmh = 118.0
      ..isCompleted = true;

    if (withRoute) {
      trip.routePoints = [
        RoutePoint(
          latitude: -1.2921,
          longitude: 36.8219,
          speedKmh: 40.0,
          timestampMs: now.millisecondsSinceEpoch,
        ),
        RoutePoint(
          latitude: -1.2850,
          longitude: 36.8350,
          speedKmh: 85.0,
          timestampMs: now.add(const Duration(minutes: 10)).millisecondsSinceEpoch,
        ),
        RoutePoint(
          latitude: -1.2750,
          longitude: 36.8500,
          speedKmh: 118.0,
          timestampMs: now.add(const Duration(minutes: 20)).millisecondsSinceEpoch,
        ),
      ];
    }
    return trip;
  }

  group('Route Mini-Map, Speed Chart & Share Studio Tests', () {
    testWidgets(
      'MinimalTripCard renders full-height MinimalRouteMapPreview and inline vehicle icon',
      (tester) async {
        final trip = buildSampleTrip();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MinimalTripCard(
                trip: trip,
                theme: testTheme,
                isMetric: true,
                onTap: () {},
              ),
            ),
          ),
        );

        expect(find.byType(MinimalRouteMapPreview), findsOneWidget);
        expect(find.text('Coastal Highway Run'), findsOneWidget);
        expect(find.byIcon(Icons.two_wheeler_rounded), findsOneWidget);
        expect(find.text('22.4'), findsOneWidget);
      },
    );

    testWidgets(
      'TripSpeedChartCard renders Speed Over Time header with max speed for route points and fallback when empty',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TripSpeedChartCard(
                trip: buildSampleTrip(withRoute: true),
                theme: testTheme,
                isMetric: true,
              ),
            ),
          ),
        );

        expect(find.text('Speed Over Time'), findsOneWidget);
        expect(find.text('Max 118 km/h · Drag to inspect'), findsOneWidget);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TripSpeedChartCard(
                trip: buildSampleTrip(withRoute: false),
                theme: testTheme,
                isMetric: true,
              ),
            ),
          ),
        );

        expect(
          find.textContaining('Speed timeline unavailable'),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'TripShareScreen renders swipeable poster templates with Download, Share, and Copy actions',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: TripShareScreen(trip: buildSampleTrip()),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Share Trip'), findsOneWidget);
        expect(find.text('Obsidian Route'), findsOneWidget);
        expect(find.byType(MinimalRouteMapPreview), findsWidgets);
        expect(find.text('Download'), findsOneWidget);
        expect(find.text('Share'), findsOneWidget);
        expect(find.text('Copy'), findsOneWidget);
      },
    );

    testWidgets(
      'TopStatusBar hides History & Settings icons when offloaded to bottom nav',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: TopStatusBar(
                isGpsLocked: true,
                gpsAccuracyMeters: 3.0,
                theme: testTheme,
                onOpenCompass: () {},
                onToggleHud: () {},
                onToggleOrientation: () {},
                onOpenFullscreen: () {},
                onSelectSkin: () {},
              ),
            ),
          ),
        );

        expect(find.byIcon(Icons.history_rounded), findsNothing);
        expect(find.byIcon(Icons.settings), findsNothing);
        expect(find.byIcon(Icons.explore_outlined), findsOneWidget);
        expect(find.byIcon(Icons.fullscreen_rounded), findsOneWidget);
        expect(find.byIcon(Icons.speed_rounded), findsOneWidget);
      },
    );
  });
}
