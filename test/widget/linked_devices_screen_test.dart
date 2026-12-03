import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/core/theme/hud_theme.dart';
import 'package:odo_hud/data/models/theme_config_record.dart';
import 'package:odo_hud/providers/sync_provider.dart';
import 'package:odo_hud/providers/theme_provider.dart';
import 'package:odo_hud/services/sync/e2ee_service.dart';
import 'package:odo_hud/services/sync/identity_key_store.dart';
import 'package:odo_hud/services/sync/sync_orchestrator.dart';
import 'package:odo_hud/ui/screens/settings/linked_devices_screen.dart';

class _FakeSyncNotifier extends StateNotifier<SyncUiState>
    implements SyncNotifier {
  _FakeSyncNotifier(super.state);

  final List<String> revokedIds = [];
  int revokeAllCalls = 0;

  @override
  Future<LinkedCompanionRecord> approvePairing(QrPairingPayload qr) {
    throw UnimplementedError();
  }

  @override
  Future<void> refreshCompanions() async {}

  @override
  Future<void> revokeAllCompanions() async {
    revokeAllCalls++;
    state = state.copyWith(companions: const []);
  }

  @override
  Future<void> revokeCompanion(String companionDeviceId) async {
    revokedIds.add(companionDeviceId);
    state = state.copyWith(
      companions: state.companions
          .where((c) => c.companionDeviceId != companionDeviceId)
          .toList(),
    );
  }

  @override
  Future<void> updateGatewayUrl(String url) async {
    state = state.copyWith(gatewayUrl: url);
  }
}

void main() {
  final sampleCompanions = [
    LinkedCompanionRecord(
      companionDeviceId: 'dev-1',
      deviceName: 'MacBook Pro',
      companionSignPubB64: 'sig1',
      companionDhPubB64: 'dh1',
      linkedAtMs: DateTime(2026, 12, 1, 10, 30).millisecondsSinceEpoch,
      lastSeenMs: DateTime(2026, 12, 3, 12, 0).millisecondsSinceEpoch,
    ),
    LinkedCompanionRecord(
      companionDeviceId: 'dev-2',
      deviceName: 'Office Desktop',
      companionSignPubB64: 'sig2',
      companionDhPubB64: 'dh2',
      linkedAtMs: DateTime(2026, 12, 2, 14, 15).millisecondsSinceEpoch,
      lastSeenMs: DateTime(2026, 12, 3, 12, 0).millisecondsSinceEpoch,
    ),
  ];

  Widget buildTestApp({
    required _FakeSyncNotifier syncNotifier,
    int primaryColorValue = 0xFF028AC4,
  }) {
    final config = ThemeConfigRecord()
      ..id = 1
      ..speedColorNormal = primaryColorValue;
    return ProviderScope(
      overrides: [
        hudThemeProvider.overrideWithValue(HudTheme(config)),
        syncProvider.overrideWith((ref) => syncNotifier),
      ],
      child: const MaterialApp(home: LinkedDevicesScreen()),
    );
  }

  group('LinkedDevicesScreen Tests', () {
    testWidgets(
      'hides gateway configuration, uses device wording, and applies active primary color',
      (tester) async {
        const customPrimary = 0xFF00E5FF;
        final notifier = _FakeSyncNotifier(
          const SyncUiState(
            connectionState: SyncConnectionState.disconnected,
            companions: [],
            gatewayUrl: 'http://192.168.1.99:8080',
          ),
        );

        await tester.pumpWidget(
          buildTestApp(
            syncNotifier: notifier,
            primaryColorValue: customPrimary,
          ),
        );

        // No gateway configuration or leaked API URL
        expect(find.text('Gateway Configuration'), findsNothing);
        expect(find.text('Gateway Server'), findsNothing);
        expect(find.textContaining('192.168.1.99'), findsNothing);

        // Device terminology (no Web Portal / browser references)
        expect(find.text('Linked Devices'), findsOneWidget);
        expect(find.text('Link a Device (0/4)'), findsOneWidget);
        expect(find.text('No Devices Linked'), findsOneWidget);
        expect(find.textContaining('Web Portal'), findsNothing);
        expect(find.textContaining('Browser'), findsNothing);
        expect(find.textContaining('browser'), findsNothing);

        // Link button uses active primary color
        final button = tester.widget<ElevatedButton>(
          find.byType(ElevatedButton),
        );
        final resolvedBg = button.style?.backgroundColor?.resolve({});
        expect(resolvedBg, equals(const Color(customPrimary)));
      },
    );

    testWidgets(
      'single device logout requires confirmation dialog before revoking',
      (tester) async {
        final notifier = _FakeSyncNotifier(
          SyncUiState(
            connectionState: SyncConnectionState.connected,
            companions: sampleCompanions,
            gatewayUrl: 'http://10.0.2.2:8080',
          ),
        );

        await tester.pumpWidget(buildTestApp(syncNotifier: notifier));

        expect(find.text('MacBook Pro'), findsOneWidget);
        expect(find.text('Office Desktop'), findsOneWidget);

        // Tap logout on first device -> dialog opens, nothing revoked yet
        await tester.tap(find.byIcon(Icons.logout_rounded).first);
        await tester.pumpAndSettle();

        expect(find.text('Log Out Device?'), findsOneWidget);
        expect(find.textContaining('MacBook Pro'), findsWidgets);
        expect(notifier.revokedIds, isEmpty);

        // Cancel keeps device linked
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(notifier.revokedIds, isEmpty);
        expect(find.text('MacBook Pro'), findsOneWidget);

        // Tap again and confirm Log Out -> revokes device
        await tester.tap(find.byIcon(Icons.logout_rounded).first);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Log Out'));
        await tester.pumpAndSettle();

        expect(notifier.revokedIds, equals(['dev-1']));
        expect(find.text('MacBook Pro'), findsNothing);
        expect(find.text('Office Desktop'), findsOneWidget);
      },
    );

    testWidgets(
      'log out all devices requires confirmation dialog before revoking all',
      (tester) async {
        final notifier = _FakeSyncNotifier(
          SyncUiState(
            connectionState: SyncConnectionState.connected,
            companions: sampleCompanions,
            gatewayUrl: 'http://10.0.2.2:8080',
          ),
        );

        await tester.pumpWidget(buildTestApp(syncNotifier: notifier));

        // Tap Log Out All -> dialog opens, nothing revoked yet
        await tester.tap(find.text('Log Out All Linked Devices'));
        await tester.pumpAndSettle();

        expect(find.text('Log Out All Devices?'), findsOneWidget);
        expect(notifier.revokeAllCalls, equals(0));

        // Cancel keeps all devices linked
        await tester.tap(find.text('Cancel'));
        await tester.pumpAndSettle();
        expect(notifier.revokeAllCalls, equals(0));
        expect(find.text('MacBook Pro'), findsOneWidget);

        // Confirm Log Out All -> revokes all
        await tester.tap(find.text('Log Out All Linked Devices'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Log Out All'));
        await tester.pumpAndSettle();

        expect(notifier.revokeAllCalls, equals(1));
        expect(find.text('MacBook Pro'), findsNothing);
        expect(find.text('Office Desktop'), findsNothing);
      },
    );
  });
}
