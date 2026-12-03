import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/core/theme/hud_theme.dart';
import 'package:odo_hud/data/models/theme_config_record.dart';
import 'package:odo_hud/data/models/trip_record.dart';
import 'package:odo_hud/ui/screens/trip_history_screen.dart';
import 'package:odo_hud/ui/widgets/action_bar.dart';
import 'package:odo_hud/ui/widgets/top_status_bar.dart';

void main() {
  final testTheme = HudTheme(ThemeConfigRecord()..id = 1);

  group('Trip Recording & Toolbar Tests', () {
    testWidgets(
        'TopStatusBar omits REC counter pill and renders all icons cleanly on narrow width',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: TopStatusBar(
                isGpsLocked: true,
                gpsAccuracyMeters: 2.0,
                theme: testTheme,
                onOpenSettings: () {},
                onOpenTripHistory: () {},
                onOpenFullscreen: () {},
                onOpenCompass: () {},
                onToggleHud: () {},
                onToggleOrientation: () {},
                onSelectSkin: () {},
                isRecordingTrip: true,
                recordedTripSeconds: 125,
                recordedTripDistanceKm: 1.4,
              ),
            ),
          ),
        ),
      );

      // Verify REC counter pill is NOT rendered in the top bar
      expect(find.textContaining('REC'), findsNothing);
      expect(find.textContaining('00:02:05'), findsNothing);

      // Verify all 7 top bar icons are present without overflow
      expect(find.byIcon(Icons.explore_outlined), findsOneWidget);
      expect(find.byIcon(Icons.flip_rounded), findsOneWidget);
      expect(find.byIcon(Icons.stay_current_landscape_rounded), findsOneWidget);
      expect(find.byIcon(Icons.fullscreen_rounded), findsOneWidget);
      expect(find.byIcon(Icons.history_rounded), findsOneWidget);
      expect(find.byIcon(Icons.speed_rounded), findsOneWidget);
      expect(find.byIcon(Icons.settings), findsOneWidget);
    });

    testWidgets(
        'ActionBar shows only Start before recording and only Pause & Stop when recording',
        (tester) async {
      bool recordToggled = false;

      // When NOT recording: only Start button is visible
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActionBar(
              isHudMirrored: false,
              onToggleHud: () {},
              isLandscape: false,
              onToggleOrientation: () {},
              isRecordingTrip: false,
              onToggleRecording: () => recordToggled = true,
              theme: testTheme,
            ),
          ),
        ),
      );

      expect(find.text('Start'), findsOneWidget);
      expect(find.text('Stop'), findsNothing);
      expect(find.text('Pause'), findsNothing);
      expect(find.byIcon(Icons.pause_rounded), findsNothing);
      expect(find.byIcon(Icons.refresh_rounded), findsNothing);

      await tester.tap(find.text('Start'));
      expect(recordToggled, isTrue);

      // When recording IS active: only Pause and Stop are visible (no Reset)
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActionBar(
              isHudMirrored: false,
              onToggleHud: () {},
              isLandscape: false,
              onToggleOrientation: () {},
              isRecordingTrip: true,
              onToggleRecording: () {},
              theme: testTheme,
            ),
          ),
        ),
      );

      expect(find.text('Stop'), findsOneWidget);
      expect(find.text('Pause'), findsOneWidget);
      expect(find.text('Start'), findsNothing);
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);
      expect(find.byIcon(Icons.refresh_rounded), findsNothing);
    });

    testWidgets('ActionBar toggles between Pause and Resume states',
        (tester) async {
      bool pauseToggled = false;

      // Active recording and not paused
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActionBar(
              isRecordingTrip: true,
              onToggleRecording: () {},
              isTripPaused: false,
              onTogglePause: () => pauseToggled = true,
              theme: testTheme,
            ),
          ),
        ),
      );

      expect(find.text('Pause'), findsOneWidget);
      expect(find.byIcon(Icons.pause_rounded), findsOneWidget);

      await tester.tap(find.text('Pause'));
      expect(pauseToggled, isTrue);

      // Active recording and paused
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ActionBar(
              isRecordingTrip: true,
              onToggleRecording: () {},
              isTripPaused: true,
              onTogglePause: () {},
              theme: testTheme,
            ),
          ),
        ),
      );

      expect(find.text('Resume'), findsOneWidget);
      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
    });

    testWidgets(
        'TripHistoryScreen renders empty state without throwing type error',
        (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: TripHistoryScreen(
              tripsStream: Stream.value(<TripRecord>[]),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump();

      expect(find.text('Trip Summary'), findsOneWidget);
      expect(find.text('No Recorded Trips Yet'), findsOneWidget);
      expect(find.text('Back to Dashboard'), findsOneWidget);
    });

    testWidgets('TripHistoryScreen renders Trip Summary dashboard with KPIs, charts, and minimalistic cards',
        (tester) async {
      final trip1 = TripRecord()
        ..id = 1
        ..title = 'Sunday Morning Trip'
        ..startTime = DateTime(2026, 10, 4, 9, 0)
        ..distanceKm = 15.0
        ..durationSeconds = 1800
        ..movingDurationSeconds = 1800
        ..avgSpeedKmh = 30.0
        ..topSpeedKmh = 50.0
        ..rideMode = 'car';

      final trip2 = TripRecord()
        ..id = 2
        ..title = 'Sunset Cruise'
        ..startTime = DateTime(2026, 10, 3, 18, 0)
        ..distanceKm = 25.0
        ..durationSeconds = 3600
        ..movingDurationSeconds = 3600
        ..avgSpeedKmh = 25.0
        ..topSpeedKmh = 60.0
        ..rideMode = 'motorbike';

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: TripHistoryScreen(
              tripsStream: Stream.value([trip1, trip2]),
            ),
          ),
        ),
      );

      await tester.pump();
      await tester.pump();

      // Verify Trip Summary header, filter tabs, and KPI cards
      expect(find.text('Trip Summary'), findsOneWidget);
      expect(find.text('All'), findsOneWidget);
      expect(find.text('Car'), findsOneWidget);
      expect(find.text('Motorbike'), findsOneWidget);
      expect(find.text('Total Distance'), findsOneWidget);
      expect(find.text('40.0'), findsOneWidget); // 15 + 25
      expect(find.text('Active Time'), findsOneWidget);
      expect(find.text('01:30:00'), findsOneWidget); // 1800 + 3600
      expect(find.text('Peak Speed'), findsOneWidget);
      expect(find.text('60'), findsOneWidget); // max(50, 60)
      expect(find.text('Total Trips'), findsOneWidget);
      expect(find.text('2'), findsOneWidget);
    });
  });
}
