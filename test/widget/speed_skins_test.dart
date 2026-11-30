import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/core/theme/hud_theme.dart';
import 'package:odo_hud/data/models/theme_config_record.dart';
import 'package:odo_hud/models/speed_display_skin.dart';
import 'package:odo_hud/ui/widgets/skins/classic_speed_skin.dart';
import 'package:odo_hud/ui/widgets/skins/cockpit_speed_skin.dart';
import 'package:odo_hud/ui/widgets/skins/digital_speed_skin.dart';
import 'package:odo_hud/ui/widgets/skins/map_speed_skin.dart';
import 'package:odo_hud/ui/widgets/settings/max_speed_selection_sheet.dart';
import 'package:odo_hud/ui/widgets/speed_display.dart';
import 'package:odo_hud/ui/widgets/speed_skin_selection_sheet.dart';

void main() {
  group('Speedometer Skins Tests', () {
    testWidgets('SpeedDisplay renders DigitalSpeedSkin by default', (
      tester,
    ) async {
      final config = ThemeConfigRecord()
        ..id = 1
        ..speedSkin = 'digital';
      final theme = HudTheme(config);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpeedDisplay(
              currentSpeed: 75,
              speedKmh: 75,
              isMetric: true,
              theme: theme,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byType(DigitalSpeedSkin), findsOneWidget);
      expect(find.text('75'), findsOneWidget);
      expect(find.text('KM / H'), findsOneWidget);
    });

    testWidgets(
      'SpeedDisplay renders ClassicSpeedSkin with analog dial and center speed',
      (tester) async {
        final config = ThemeConfigRecord()
          ..id = 1
          ..speedSkin = 'classic'
          ..maxSpeedKmh = 180.0;
        final theme = HudTheme(config);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SpeedDisplay(
                currentSpeed: 95,
                speedKmh: 95,
                isMetric: true,
                theme: theme,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(ClassicSpeedSkin), findsOneWidget);
        expect(find.byType(CustomPaint), findsWidgets);
        expect(find.text('95'), findsOneWidget);
        expect(find.text('KM/H'), findsOneWidget);
      },
    );

    testWidgets(
      'SpeedDisplay renders CockpitSpeedSkin with 90 deg arc and HUD readout',
      (tester) async {
        final config = ThemeConfigRecord()
          ..id = 1
          ..speedSkin = 'cockpit'
          ..maxSpeedKmh = 180.0;
        final theme = HudTheme(config);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SpeedDisplay(
                currentSpeed: 110,
                speedKmh: 110,
                isMetric: true,
                theme: theme,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byType(CockpitSpeedSkin), findsOneWidget);
        expect(find.byType(CustomPaint), findsWidgets);
        expect(find.text('110'), findsOneWidget);
        expect(find.text('KM/H'), findsOneWidget);
      },
    );

    testWidgets('SpeedDisplay triggers onTap callback when tapped', (
      tester,
    ) async {
      final config = ThemeConfigRecord()..id = 1;
      final theme = HudTheme(config);
      bool tapped = false;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SpeedDisplay(
              currentSpeed: 50,
              speedKmh: 50,
              isMetric: true,
              theme: theme,
              onTap: () => tapped = true,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byType(SpeedDisplay));
      expect(tapped, isTrue);
    });

    testWidgets(
      'SpeedSkinSelectionSheet renders Digital, Classic, Cockpit, and Map chips',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: SpeedSkinSelectionSheet(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('SPEEDOMETER SKIN'), findsOneWidget);
        expect(find.text('Digital'), findsOneWidget);
        expect(find.text('Classic'), findsOneWidget);
        expect(find.text('Cockpit'), findsOneWidget);
        expect(find.text('Map'), findsOneWidget);
        // Verify descriptions and max scale are not present in this sheet
        expect(find.textContaining('MAX SCALE'), findsNothing);
      },
    );

    testWidgets(
      'SpeedDisplay renders MapSpeedSkin with speed pill and does not intercept map tap',
      (tester) async {
        final config = ThemeConfigRecord()
          ..id = 1
          ..speedSkin = 'map';
        final theme = HudTheme(config);
        bool outerTapped = false;

        await tester.pumpWidget(
          ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: SpeedDisplay(
                  currentSpeed: 88,
                  speedKmh: 88,
                  isMetric: true,
                  theme: theme,
                  onTap: () => outerTapped = true,
                  mapBuilderOverride: (_) => Container(
                    key: const Key('mock_google_map'),
                    color: Colors.black,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        expect(find.byType(MapSpeedSkin), findsOneWidget);
        expect(find.byKey(const Key('mock_google_map')), findsOneWidget);
        expect(find.text('88'), findsOneWidget);
        expect(find.text('KM/H'), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('mock_google_map')),
          warnIfMissed: false,
        );
        expect(outerTapped, isFalse);
      },
    );

    testWidgets(
      'MaxSpeedSelectionSheet renders MAX SPEED SCALE and presets',
      (tester) async {
        await tester.pumpWidget(
          const ProviderScope(
            child: MaterialApp(
              home: Scaffold(
                body: MaxSpeedSelectionSheet(),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('MAX SPEED SCALE'), findsOneWidget);
        expect(find.text('Gauge Max Limit'), findsOneWidget);
        expect(find.text('QUICK PRESETS'), findsOneWidget);
      },
    );

    test('SpeedDisplaySkin enum parse and properties', () {
      expect(SpeedDisplaySkin.fromString('digital'), SpeedDisplaySkin.digital);
      expect(SpeedDisplaySkin.fromString('classic'), SpeedDisplaySkin.classic);
      expect(SpeedDisplaySkin.fromString('cockpit'), SpeedDisplaySkin.cockpit);
      expect(SpeedDisplaySkin.fromString('map'), SpeedDisplaySkin.map);
      expect(SpeedDisplaySkin.fromString(null), SpeedDisplaySkin.digital);

      expect(SpeedDisplaySkin.digital.label, 'Digital');
      expect(SpeedDisplaySkin.classic.label, 'Classic');
      expect(SpeedDisplaySkin.cockpit.label, 'Cockpit');
      expect(SpeedDisplaySkin.map.label, 'Map');
    });
  });
}
