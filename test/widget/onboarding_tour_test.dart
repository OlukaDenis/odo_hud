import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/core/theme/hud_theme.dart';
import 'package:odo_hud/data/models/theme_config_record.dart';
import 'package:odo_hud/ui/screens/onboarding_screen.dart';
import 'package:odo_hud/ui/widgets/dashboard_tour_overlay.dart';
import 'package:odo_hud/ui/widgets/onboarding_progress_dots.dart';

void main() {
  final testTheme = HudTheme(ThemeConfigRecord()..id = 1);

  group('Onboarding & Dashboard Tour Tests', () {
    testWidgets(
      'OnboardingScreen shows 3 feature slides, progress dots, and unified Permissions slide',
      (tester) async {
        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: OnboardingScreen(onFinish: () {}),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Slide 1
        expect(find.text('Live Speed & HUD Skins'), findsOneWidget);
        expect(find.byType(OnboardingProgressDots), findsOneWidget);
        expect(find.text('Skip'), findsOneWidget);
        expect(find.text('Next'), findsOneWidget);

        // Advance to Slide 2
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Background Trip Tracking'), findsOneWidget);

        // Advance to Slide 3
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Floating HUD & Insights'), findsOneWidget);

        // Advance to Slide 4 (Unified Permissions)
        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();
        expect(find.text('Ready for the road'), findsOneWidget);
        expect(find.text('GPS Location'), findsOneWidget);
        expect(find.text('Notifications'), findsOneWidget);
        expect(find.text('Battery Whitelist'), findsOneWidget);
        expect(find.text('Floating HUD Overlay'), findsOneWidget);
        expect(find.text('OEM Autostart Guide'), findsOneWidget);
      },
    );

    testWidgets(
      'DashboardTourOverlay advances through spotlight steps and supports Skip',
      (tester) async {
        final key1 = GlobalKey();
        final key2 = GlobalKey();
        int stepIndex = 0;
        bool skipped = false;

        final steps = [
          TourSpotlightStep(
            targetKey: key1,
            title: 'Speedometer & Skins',
            description: 'Tap to switch skins.',
            icon: Icons.speed_rounded,
          ),
          TourSpotlightStep(
            targetKey: key2,
            title: 'Trip Summary',
            description: 'View charts and backups.',
            icon: Icons.history_rounded,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            home: StatefulBuilder(
              builder: (context, setState) {
                return Scaffold(
                  body: Stack(
                    children: [
                      Column(
                        children: [
                          SizedBox(key: key1, width: 120, height: 60),
                          SizedBox(key: key2, width: 120, height: 60),
                        ],
                      ),
                      DashboardTourOverlay(
                        steps: steps,
                        currentStep: stepIndex,
                        theme: testTheme,
                        onNext: () => setState(() => stepIndex++),
                        onSkip: () => skipped = true,
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Speedometer & Skins'), findsOneWidget);
        expect(find.text('1/2'), findsOneWidget);
        expect(find.text('Next'), findsOneWidget);

        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();

        expect(find.text('Trip Summary'), findsOneWidget);
        expect(find.text('2/2'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);

        await tester.tap(find.text('Skip'));
        expect(skipped, isTrue);
      },
    );
  });
}
