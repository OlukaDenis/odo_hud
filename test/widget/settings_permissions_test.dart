import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/ui/screens/permissions_screen.dart';
import 'package:odo_hud/ui/screens/settings_screen.dart';

void main() {
  group('Settings & Permissions Screen Tests', () {
    testWidgets('SettingsScreen renders speed units at top and section cards',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: SettingsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify Units & Scale Card is present on top
      expect(find.text('UNITS & SCALE'), findsOneWidget);
      expect(find.text('Speed Unit'), findsOneWidget);
      expect(find.text('Distance Unit'), findsOneWidget);
      expect(find.text('KM/H'), findsOneWidget);
      expect(find.text('km'), findsOneWidget);

      // Verify Speed Calibration Card
      expect(find.text('CALIBRATION'), findsOneWidget);
      expect(find.text('Speed Offset'), findsOneWidget);

      // Verify Display Card
      await tester.scrollUntilVisible(
        find.text('Floating HUD'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('DISPLAY'), findsOneWidget);
      expect(find.text('Appearance'), findsOneWidget);
      expect(find.text('Dark'), findsOneWidget);
      expect(find.text('Speed Font'), findsOneWidget);
      expect(find.text('Colors'), findsOneWidget);
      expect(find.text('Floating HUD'), findsOneWidget);

      // Scroll down to alerts, permissions, and data
      await tester.scrollUntilVisible(
        find.text('Permissions & Overlay'),
        120,
        scrollable: find.byType(Scrollable).first,
      );

      expect(find.text('ALERTS'), findsOneWidget);
      expect(find.text('Speed Limits'), findsOneWidget);
      expect(find.text('SYSTEM'), findsOneWidget);
      expect(find.text('Permissions & Overlay'), findsOneWidget);
    });

    testWidgets('PermissionsScreen renders detailed system and OEM tuning',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: PermissionsScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Verify Screen Header
      expect(find.text('Permissions'), findsOneWidget);

      // Verify Detailed Permission Items
      expect(find.text('GPS Location'), findsOneWidget);
      expect(find.text('Notifications'), findsOneWidget);
      expect(find.text('Battery Whitelist'), findsOneWidget);
      expect(find.text('Floating HUD Overlay'), findsOneWidget);
      expect(find.text('OEM Autostart Guide'), findsOneWidget);
    });
  });
}
