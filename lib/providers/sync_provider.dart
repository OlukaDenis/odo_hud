import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/sync/e2ee_service.dart';
import '../services/sync/identity_key_store.dart';
import '../services/sync/sync_orchestrator.dart';

class SyncUiState {
  final SyncConnectionState connectionState;
  final List<LinkedCompanionRecord> companions;
  final String gatewayUrl;
  final bool isPairing;

  const SyncUiState({
    this.connectionState = SyncConnectionState.disconnected,
    this.companions = const [],
    this.gatewayUrl = '',
    this.isPairing = false,
  });

  SyncUiState copyWith({
    SyncConnectionState? connectionState,
    List<LinkedCompanionRecord>? companions,
    String? gatewayUrl,
    bool? isPairing,
  }) {
    return SyncUiState(
      connectionState: connectionState ?? this.connectionState,
      companions: companions ?? this.companions,
      gatewayUrl: gatewayUrl ?? this.gatewayUrl,
      isPairing: isPairing ?? this.isPairing,
    );
  }
}

final syncProvider = StateNotifierProvider<SyncNotifier, SyncUiState>((ref) {
  return SyncNotifier();
});

class SyncNotifier extends StateNotifier<SyncUiState> {
  StreamSubscription<SyncConnectionState>? _connSub;
  StreamSubscription<List<LinkedCompanionRecord>>? _compSub;

  SyncNotifier()
      : super(
          SyncUiState(
            connectionState: SyncOrchestrator.instance.connectionState,
            gatewayUrl: SyncOrchestrator.instance.gatewayUrl,
          ),
        ) {
    _connSub = SyncOrchestrator.instance.connectionStateStream.listen((conn) {
      state = state.copyWith(connectionState: conn);
    });
    _compSub = SyncOrchestrator.instance.companionsStream.listen((list) {
      state = state.copyWith(companions: list);
    });
    _loadInitial();
  }

  Future<void> _loadInitial() async {
    final companions = await IdentityKeyStore.instance.loadCompanions();
    state = state.copyWith(
      companions: companions,
      gatewayUrl: SyncOrchestrator.instance.gatewayUrl,
    );
  }

  Future<LinkedCompanionRecord> approvePairing(QrPairingPayload qr) async {
    state = state.copyWith(isPairing: true);
    try {
      final linked = await SyncOrchestrator.instance.approveQrPairing(qr);
      state = state.copyWith(
        isPairing: false,
        gatewayUrl: SyncOrchestrator.instance.gatewayUrl,
      );
      return linked;
    } catch (_) {
      state = state.copyWith(isPairing: false);
      rethrow;
    }
  }

  Future<void> revokeCompanion(String companionDeviceId) async {
    await SyncOrchestrator.instance.revokeCompanion(companionDeviceId);
  }

  Future<void> revokeAllCompanions() async {
    await SyncOrchestrator.instance.revokeAllCompanions();
  }

  Future<void> refreshCompanions() async {
    await SyncOrchestrator.instance.syncCompanionsWithServer();
  }

  Future<void> updateGatewayUrl(String url) async {
    await SyncOrchestrator.instance.setGatewayUrl(url);
    state = state.copyWith(gatewayUrl: SyncOrchestrator.instance.gatewayUrl);
  }

  @override
  void dispose() {
    _connSub?.cancel();
    _compSub?.cancel();
    super.dispose();
  }
}
