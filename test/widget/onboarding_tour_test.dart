import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/core/theme/hud_theme.dart';
import 'package:odo_hud/data/models/theme_config_record.dart';
import 'package:odo_hud/ui/screens/onboarding_screen.dart';
import 'package:odo_hud/ui/widgets/dashboard_tour_overlay.dart';
import 'package:odo_hud/ui/widgets/notification_permission_sheet.dart';
import 'package:odo_hud/ui/widgets/onboarding_progress_dots.dart';
import 'package:odo_hud/ui/widgets/permission_card.dart';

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
        expect(find.text(PermissionCopy.locationTitle), findsOneWidget);
        expect(find.text(PermissionCopy.locationDescription), findsOneWidget);
        expect(find.text(PermissionCopy.notificationsTitle), findsOneWidget);
        expect(
          find.text(PermissionCopy.notificationsDescription),
          findsOneWidget,
        );
        expect(find.text(PermissionCopy.batteryTitle), findsOneWidget);
        expect(find.text(PermissionCopy.overlayTitle), findsOneWidget);
        expect(find.text('OEM Autostart Guide'), findsOneWidget);

        // Verify Get Started is disabled with helper note until GPS Location is granted
        expect(find.text('Get Started'), findsOneWidget);
        expect(
          find.text('Allow GPS Location above to get started'),
          findsOneWidget,
        );
        final getStartedBtn = tester.widget<ElevatedButton>(
          find.widgetWithText(ElevatedButton, 'Get Started'),
        );
        expect(getStartedBtn.onPressed, isNull);
      },
    );

    testWidgets(
      'NotificationPermissionSheet displays explanation, Allow CTA, and Not Now dismissal',
      (tester) async {
        bool allowTapped = false;
        bool? sheetResult;

        await tester.pumpWidget(
          MaterialApp(
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    onPressed: () async {
                      sheetResult = await NotificationPermissionSheet.show(
                        context,
                        theme: testTheme,
                        onAllow: () async {
                          allowTapped = true;
                          return true;
                        },
                      );
                    },
                    child: const Text('Open Sheet'),
                  ),
                ),
              ),
            ),
          ),
        );

        // Open and dismiss via Not Now
        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();
        expect(find.text('Enable Trip Notifications'), findsOneWidget);
        expect(find.text('Live Trip Glance'), findsOneWidget);
        expect(find.text('Uninterrupted Background GPS'), findsOneWidget);
        expect(find.text('Allow Notifications'), findsOneWidget);
        expect(find.text('Not Now'), findsOneWidget);

        await tester.tap(find.text('Not Now'));
        await tester.pumpAndSettle();
        expect(sheetResult, isFalse);
        expect(allowTapped, isFalse);

        // Re-open and tap Allow Notifications
        await tester.tap(find.text('Open Sheet'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Allow Notifications'));
        await tester.pumpAndSettle();
        expect(allowTapped, isTrue);
        expect(sheetResult, isTrue);
      },
    );

    testWidgets(
      'DashboardTourOverlay advances, steps back, and supports Skip',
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
                        onPrevious: () => setState(() => stepIndex--),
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
        expect(find.text('Back'), findsNothing);

        await tester.tap(find.text('Next'));
        await tester.pumpAndSettle();

        expect(find.text('Trip Summary'), findsOneWidget);
        expect(find.text('2/2'), findsOneWidget);
        expect(find.text('Done'), findsOneWidget);
        expect(find.text('Back'), findsOneWidget);

        await tester.tap(find.text('Back'));
        await tester.pumpAndSettle();
        expect(find.text('Speedometer & Skins'), findsOneWidget);
        expect(find.text('1/2'), findsOneWidget);

        await tester.tap(find.text('Skip'));
        expect(skipped, isTrue);
      },
    );
  });
}
