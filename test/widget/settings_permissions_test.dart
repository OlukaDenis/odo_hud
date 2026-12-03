import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/providers/dashboard_tour_provider.dart';
import 'package:odo_hud/providers/navigation_tab_provider.dart';
import 'package:odo_hud/ui/screens/permissions_screen.dart';
import 'package:odo_hud/ui/screens/settings/about_settings_screen.dart';
import 'package:odo_hud/ui/screens/settings/display_settings_screen.dart';
import 'package:odo_hud/ui/screens/settings/privacy_policy_screen.dart';
import 'package:odo_hud/ui/screens/settings/units_settings_screen.dart';
import 'package:odo_hud/ui/screens/settings_screen.dart';
import 'package:odo_hud/ui/widgets/permission_card.dart';

void main() {
  group('Settings & Permissions Screen Tests', () {
    testWidgets(
      'SettingsScreen renders modular hub with Units, Display, inline cards, and About',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: SettingsScreen(),
            ),
          ),
        );

        await tester.pumpAndSettle();

        // Top Preferences hub links
        expect(find.text('Settings'), findsOneWidget);
        expect(find.text('PREFERENCES'), findsOneWidget);
        expect(find.text('Units'), findsOneWidget);
        expect(find.text('Display'), findsOneWidget);

        // Inline cards kept directly on SettingsScreen
        expect(find.text('CALIBRATION'), findsOneWidget);
        expect(find.text('Speed Offset'), findsOneWidget);
        expect(find.text('ALERTS'), findsOneWidget);
        expect(find.text('Speed Limits'), findsOneWidget);

        await tester.scrollUntilVisible(
          find.text('About OdoHUD'),
          150,
          scrollable: find.byType(Scrollable).first,
        );

        expect(find.text('SYSTEM'), findsOneWidget);
        expect(find.text('Permissions & Overlay'), findsOneWidget);
        expect(find.text('DATA'), findsOneWidget);
        expect(find.text('Export Trips (CSV)'), findsOneWidget);
        expect(find.text('Import Trips (CSV)'), findsOneWidget);
        expect(find.text('ABOUT'), findsOneWidget);
        expect(find.text('About OdoHUD'), findsOneWidget);
      },
    );

    testWidgets(
      'UnitsSettingsScreen and DisplaySettingsScreen render their dedicated controls',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: UnitsSettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Units'), findsOneWidget);
        expect(find.text('Speed Unit'), findsOneWidget);
        expect(find.text('Max Speed Scale'), findsOneWidget);
        expect(find.text('Distance Unit'), findsOneWidget);

        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: DisplaySettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('Display'), findsOneWidget);
        expect(find.text('Speedometer Skin'), findsOneWidget);
        expect(find.text('Map Theme'), findsOneWidget);
        expect(find.text('Appearance'), findsOneWidget);
        expect(find.text('Speed Font'), findsOneWidget);
        expect(find.text('Colors'), findsOneWidget);
        expect(find.text('Floating HUD'), findsOneWidget);
      },
    );

    testWidgets(
      'AboutSettingsScreen renders description, Replay App Tour, and opens Privacy Policy',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(home: AboutSettingsScreen()),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('About'), findsOneWidget);
        expect(find.text('OdoHUD'), findsOneWidget);
        expect(find.textContaining('offline-first GPS odometer'), findsOneWidget);
        expect(find.text('Privacy Policy'), findsOneWidget);
        expect(find.text('Replay App Tour'), findsOneWidget);

        await tester.tap(find.text('Privacy Policy'));
        await tester.pumpAndSettle();

        expect(find.byType(PrivacyPolicyScreen), findsOneWidget);
        expect(find.text('100% On-Device Storage'), findsOneWidget);
        await tester.scrollUntilVisible(
          find.text('No Ads or Third-Party Tracking'),
          150,
          scrollable: find.byType(Scrollable).first,
        );
        expect(find.text('No Ads or Third-Party Tracking'), findsOneWidget);
      },
    );

    testWidgets('PermissionsScreen renders detailed permission cards and OEM tuning',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: PermissionsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('Permissions'), findsOneWidget);
      expect(find.text(PermissionCopy.locationTitle), findsOneWidget);
      expect(find.text(PermissionCopy.locationDescription), findsOneWidget);
      expect(find.text(PermissionCopy.notificationsTitle), findsOneWidget);
      expect(
        find.text(PermissionCopy.notificationsDescription),
        findsOneWidget,
      );
      expect(find.text(PermissionCopy.batteryTitle), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('OEM Autostart Guide'),
        150,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text(PermissionCopy.overlayTitle), findsOneWidget);
      expect(find.text(PermissionCopy.overlayDescription), findsOneWidget);
      expect(find.text('OEM Autostart Guide'), findsOneWidget);
    });

    testWidgets(
      'AboutSettingsScreen Replay App Tour switches to HUD tab and activates polished tour',
      (tester) async {
        final container = ProviderContainer();
        addTearDown(container.dispose);
        container.read(mainTabProvider.notifier).state = 2;

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(
              home: AboutSettingsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.text('Replay App Tour'));
        await tester.pumpAndSettle();

        expect(container.read(mainTabProvider), 0);
        expect(container.read(dashboardTourProvider).isActive, isTrue);
        expect(container.read(dashboardTourProvider).currentStep, 0);
      },
    );
  });
}
