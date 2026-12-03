import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../../core/constants/app_constants.dart';
import '../../data/database/isar_service.dart';
import '../../data/models/trip_record.dart';
import '../../models/ride_mode.dart';
import '../../models/route_point.dart';
import 'double_ratchet.dart';
import 'e2ee_service.dart';
import 'identity_key_store.dart';

enum SyncConnectionState { disconnected, connecting, connected }

/// Coordinates persistent WebSocket connectivity, QR pairing completion,
/// chunked gzipped E2EE initial history transfer, real-time live ride streaming,
/// and incoming encrypted Web -> Mobile commands (rename/delete/resync).
class SyncOrchestrator {
  SyncOrchestrator._();
  static final SyncOrchestrator instance = SyncOrchestrator._();

  static const _prefGatewayUrl = 'sync_gateway_url';
  static const _uuid = Uuid();

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _wsSub;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  int _reconnectAttempts = 0;
  bool _shouldStayConnected = false;
  DateTime _lastLivePush = DateTime.fromMillisecondsSinceEpoch(0);
  Future<void> _sendQueue = Future.value();

  Future<T> _enqueueSend<T>(Future<T> Function() action) {
    final completer = Completer<T>();
    _sendQueue = _sendQueue.then((_) async {
      try {
        completer.complete(await action());
      } catch (e, st) {
        completer.completeError(e, st);
      }
    }).catchError((_) {});
    return completer.future;
  }

  String _gatewayUrl = AppConstants.defaultSyncGatewayUrl;
  SyncConnectionState _connectionState = SyncConnectionState.disconnected;

  final _stateController = StreamController<SyncConnectionState>.broadcast();
  final _companionsController =
      StreamController<List<LinkedCompanionRecord>>.broadcast();

  Stream<SyncConnectionState> get connectionStateStream =>
      _stateController.stream;
  Stream<List<LinkedCompanionRecord>> get companionsStream =>
      _companionsController.stream;
  SyncConnectionState get connectionState => _connectionState;
  String get gatewayUrl => _gatewayUrl;

  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _gatewayUrl =
        prefs.getString(_prefGatewayUrl) ?? AppConstants.defaultSyncGatewayUrl;
    await IdentityKeyStore.instance.getOrCreateIdentity();
    final companions = await IdentityKeyStore.instance.loadCompanions();
    _companionsController.add(companions);
    if (companions.isNotEmpty) {
      unawaited(connect());
    }
  }

  Future<void> setGatewayUrl(String url) async {
    final cleaned = url.trim().replaceAll(RegExp(r'/+$'), '');
    if (cleaned.isEmpty) return;
    _gatewayUrl = cleaned;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefGatewayUrl, cleaned);
    if (_shouldStayConnected) {
      await disconnect();
      await connect();
    }
  }

  String _wsUrl() {
    final base = _gatewayUrl.replaceFirst(RegExp(r'^http'), 'ws');
    return '$base/v1/ws';
  }

  Future<Map<String, String>> _signedHeaders(
    String method,
    String path,
    List<int> body,
  ) async {
    final id = await IdentityKeyStore.instance.getOrCreateIdentity();
    final ts = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final sig = await E2eeService.signHTTPAuth(
      signKeyPair: id.signKeyPair,
      method: method,
      path: path,
      timestampUnixSec: ts,
      body: body,
    );
    return {
      'X-Device-Id': id.primaryDeviceId,
      'X-Device-Role': 'primary',
      'X-Timestamp': '$ts',
      'X-Signature': sig,
    };
  }

  /// Connects the persistent WebSocket (foreground-active & active-trip background).
  Future<void> connect() async {
    _shouldStayConnected = true;
    if (_connectionState == SyncConnectionState.connected ||
        _connectionState == SyncConnectionState.connecting) {
      return;
    }

    _setConnectionState(SyncConnectionState.connecting);
    try {
      await IdentityKeyStore.instance.getOrCreateIdentity();
      final channel = WebSocketChannel.connect(Uri.parse(_wsUrl()));
      _channel = channel;

      _wsSub = channel.stream.listen(
        (raw) {
          try {
            final frame = jsonDecode(raw as String) as Map<String, dynamic>;
            unawaited(_handleFrame(frame));
          } catch (e) {
            debugPrint('SyncOrchestrator malformed WS frame: $e');
          }
        },
        onError: (_) => _handleSocketClosed(),
        onDone: _handleSocketClosed,
      );
    } catch (e) {
      debugPrint('SyncOrchestrator WS connect failed: $e');
      _handleSocketClosed();
    }
  }

  Future<void> disconnect() async {
    _shouldStayConnected = false;
    _pingTimer?.cancel();
    _pingTimer = null;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _wsSub?.cancel();
    _wsSub = null;
    await _channel?.sink.close();
    _channel = null;
    _setConnectionState(SyncConnectionState.disconnected);
  }

  void _handleSocketClosed() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _channel = null;
    _setConnectionState(SyncConnectionState.disconnected);
    if (_shouldStayConnected) {
      final delayMs = (1000 * (1 << _reconnectAttempts.clamp(0, 5))).clamp(1000, 30000);
      _reconnectAttempts++;
      _reconnectTimer?.cancel();
      _reconnectTimer = Timer(Duration(milliseconds: delayMs), () {
        if (_shouldStayConnected) unawaited(connect());
      });
    }
  }

  void _setConnectionState(SyncConnectionState next) {
    _connectionState = next;
    if (!_stateController.isClosed) {
      _stateController.add(next);
    }
  }

  Future<void> _handleFrame(Map<String, dynamic> frame) async {
    final type = frame['type'] as String?;
    final payload = frame['payload'] as Map<String, dynamic>?;

    switch (type) {
      case 'AUTH_CHALLENGE':
        final nonce = payload?['nonce'] as String?;
        if (nonce == null) return;
        final id = await IdentityKeyStore.instance.getOrCreateIdentity();
        final sig = await E2eeService.signWSAuth(
          signKeyPair: id.signKeyPair,
          deviceId: id.primaryDeviceId,
          role: 'primary',
          nonce: nonce,
        );
        _sendFrame('AUTH_RESPONSE', {
          'deviceId': id.primaryDeviceId,
          'role': 'primary',
          'signature': sig,
        });
        break;

      case 'AUTH_OK':
        _reconnectAttempts = 0;
        _setConnectionState(SyncConnectionState.connected);
        _startPingTimer();
        unawaited(syncCompanionsWithServer());
        unawaited(sendOdometerAndSettings());
        break;

      case 'COMPANION_UNLINKED':
        final unlinkedId = payload?['companionDeviceId'] as String?;
        if (unlinkedId != null && unlinkedId.isNotEmpty) {
          await IdentityKeyStore.instance.removeCompanion(unlinkedId);
          final remaining = await IdentityKeyStore.instance.loadCompanions();
          _companionsController.add(remaining);
          if (remaining.isEmpty) {
            await disconnect();
          }
        }
        break;

      case 'ENCRYPTED_ENVELOPE':
        if (payload != null) {
          await _handleIncomingCompanionEnvelope(payload);
        }
        break;
    }
  }

  void _startPingTimer() {
    _pingTimer?.cancel();
    _pingTimer = Timer.periodic(AppConstants.wsPingInterval, (_) {
      _sendFrame('PING', null);
    });
  }

  void _sendFrame(String type, Map<String, dynamic>? payload) {
    if (_channel == null) return;
    _channel!.sink.add(jsonEncode({
      'type': type,
      if (payload != null) 'payload': payload,
    }));
  }

  /// Signs the browser's companion certificate, registers it with the Go Gateway,
  /// initializes the Signal Double Ratchet sender session, and kicks off
  /// chunked gzipped E2EE Initial History Transfer.
  Future<LinkedCompanionRecord> approveQrPairing(QrPairingPayload qr) async {
    if (qr.gatewayHint != null && qr.gatewayHint!.isNotEmpty) {
      await setGatewayUrl(qr.gatewayHint!);
    }

    final identity = await IdentityKeyStore.instance.getOrCreateIdentity();
    final companionDeviceId = _uuid.v4();
    final issuedAtUnixSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;

    final ephemeralDh = await DoubleRatchetSession.generateX25519KeyPair();
    final certSig = await E2eeService.signLinkCertificate(
      primarySignKeyPair: identity.signKeyPair,
      primaryDeviceId: identity.primaryDeviceId,
      companionDeviceId: companionDeviceId,
      sessionId: qr.sessionId,
      companionSignPubB64: qr.companionSignPubB64,
      companionDhPubB64: qr.companionDhPubB64,
      issuedAtUnixSec: issuedAtUnixSec,
    );

    final body = jsonEncode({
      'sessionId': qr.sessionId,
      'primaryDeviceId': identity.primaryDeviceId,
      'primaryIdentitySignPub': identity.signPubB64,
      'primaryIdentityDhPub': identity.dhPubB64,
      'primaryEphemeralDhPub': base64Encode(ephemeralDh.publicKey.bytes),
      'companionDeviceId': companionDeviceId,
      'certificateSig': certSig,
      'issuedAtUnixSec': issuedAtUnixSec,
    });

    final resp = await http.post(
      Uri.parse('$_gatewayUrl/v1/pairing/complete'),
      headers: {'Content-Type': 'application/json'},
      body: body,
    );
    if (resp.statusCode < 200 || resp.statusCode >= 300) {
      throw Exception('Pairing failed (${resp.statusCode}): ${resp.body}');
    }
    final resMap = jsonDecode(resp.body) as Map<String, dynamic>;

    // Initialize Double Ratchet sender session (X3DH-style triple-DH root key)
    final companionDhPub = Uint8List.fromList(base64Decode(qr.companionDhPubB64));
    final dh1 = await DoubleRatchetSession.x25519SharedSecret(
      identity.dhKeyPair,
      companionDhPub,
    );
    final dh2 = await DoubleRatchetSession.x25519SharedSecret(
      ephemeralDh,
      companionDhPub,
    );
    final rk0 = await DoubleRatchetSession.deriveInitialRootKey(dh1, dh2);
    final ratchet = await DoubleRatchetSession.initSender(rk0, companionDhPub);

    final companion = LinkedCompanionRecord(
      companionDeviceId: companionDeviceId,
      deviceName: (resMap['deviceName'] as String?) ?? 'OdoHUD Web Browser',
      companionSignPubB64: qr.companionSignPubB64,
      companionDhPubB64: qr.companionDhPubB64,
      linkedAtMs: (resMap['linkedAtMs'] as num?)?.toInt() ??
          DateTime.now().millisecondsSinceEpoch,
      lastSeenMs: DateTime.now().millisecondsSinceEpoch,
    );

    await IdentityKeyStore.instance.saveCompanion(companion);
    await IdentityKeyStore.instance.saveRatchetSession(companionDeviceId, ratchet);
    _companionsController.add(await IdentityKeyStore.instance.loadCompanions());

    await connect();
    unawaited(sendInitialHistoryToCompanion(companionDeviceId));
    return companion;
  }

  /// Sends lifetime odometer + settings + chunked gzipped E2EE trip history batches.
  Future<void> sendInitialHistoryToCompanion(String companionDeviceId) async {
    await sendOdometerAndSettings(targetCompanionId: companionDeviceId);

    final trips = await IsarService.instance.getAllTripsWithSyncUuids();
    if (trips.isEmpty) {
      await _sendEncryptedJsonToCompanion(
        companionDeviceId: companionDeviceId,
        type: 'HISTORY_BATCH',
        data: {'trips': const [], 'batchIndex': 1, 'totalBatches': 1},
      );
      return;
    }

    const batchSize = 25;
    final totalBatches = (trips.length / batchSize).ceil();
    for (int i = 0; i < totalBatches; i++) {
      final chunk = trips.skip(i * batchSize).take(batchSize).toList();
      final payloadBytes = Uint8List.fromList(
        gzip.encode(
          utf8.encode(
            jsonEncode({
              'type': 'HISTORY_BATCH',
              'data': {
                'trips': chunk.map(_tripToWireMap).toList(),
                'batchIndex': i + 1,
                'totalBatches': totalBatches,
              },
            }),
          ),
        ),
      );
      await _uploadBlobAndNotifyCompanion(companionDeviceId, payloadBytes);
    }
  }

  /// Reconciles local linked browsers with the gateway so logouts that happened
  /// while the phone was offline are reflected immediately.
  Future<void> syncCompanionsWithServer() async {
    const path = '/v1/devices/companions';
    try {
      final headers = await _signedHeaders('GET', path, const []);
      final resp = await http.get(Uri.parse('$_gatewayUrl$path'), headers: headers);
      if (resp.statusCode != 200) return;
      final map = jsonDecode(resp.body) as Map<String, dynamic>;
      final serverList = (map['companions'] as List<dynamic>?) ?? const [];
      final activeIds = serverList
          .map((e) => (e as Map<String, dynamic>)['id'] as String?)
          .whereType<String>()
          .toSet();

      final local = await IdentityKeyStore.instance.loadCompanions();
      bool changed = false;
      for (final c in local) {
        if (!activeIds.contains(c.companionDeviceId)) {
          await IdentityKeyStore.instance.removeCompanion(c.companionDeviceId);
          changed = true;
        }
      }
      if (changed) {
        final remaining = await IdentityKeyStore.instance.loadCompanions();
        _companionsController.add(remaining);
        if (remaining.isEmpty) {
          await disconnect();
        }
      }
    } catch (e) {
      debugPrint('syncCompanionsWithServer failed: $e');
    }
  }

  Future<void> _uploadBlobAndNotifyCompanion(
    String companionDeviceId,
    Uint8List compressedPayload,
  ) {
    return _enqueueSend(() async {
      final identity = await IdentityKeyStore.instance.getOrCreateIdentity();
      final ratchet = await IdentityKeyStore.instance.loadRatchetSession(companionDeviceId);
      if (ratchet == null) return;

      final msgId = _uuid.v4();
      final enc = await ratchet.encrypt(
        compressedPayload,
        (hdr) => DoubleRatchetSession.buildEnvelopeAD(
          identity.primaryDeviceId,
          companionDeviceId,
          msgId,
          hdr,
        ),
      );
      await IdentityKeyStore.instance.saveRatchetSession(companionDeviceId, ratchet);

      const path = '/v1/sync/blobs';
      final headers = await _signedHeaders('POST', path, enc.ciphertext);
      headers['X-Recipient-Id'] = companionDeviceId;
      headers['Content-Type'] = 'application/octet-stream';

      final resp = await http.post(
        Uri.parse('$_gatewayUrl$path'),
        headers: headers,
        body: enc.ciphertext,
      );
      if (resp.statusCode < 200 || resp.statusCode >= 300) {
        debugPrint('Failed uploading encrypted history blob: ${resp.statusCode}');
        return;
      }
      final blobId = (jsonDecode(resp.body) as Map<String, dynamic>)['blobId'] as String;

      _sendFrame('ENCRYPTED_ENVELOPE', {
        'msgId': msgId,
        'senderId': identity.primaryDeviceId,
        'recipientId': companionDeviceId,
        'blobId': blobId,
        'header': enc.header.toJson(),
        'ciphertext': '',
        'sentAtMs': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  static String _colorIntToHex(int argb) =>
      '#${(argb & 0xFFFFFF).toRadixString(16).padLeft(6, '0').toUpperCase()}';

  Future<void> sendOdometerAndSettings({
    String? targetCompanionId,
    RideModeState? rideModeState,
  }) async {
    final telemetry = await IsarService.instance.getTelemetryRecord();
    final theme = await IsarService.instance.getThemeConfig();
    final data = {
      'lifetimeOdometerMeters': telemetry.lifetimeOdometerMeters,
      'isMetric': theme.isMetric,
      'distanceUnit': theme.distanceUnit,
      'speedColorNormal': _colorIntToHex(theme.speedColorNormal),
      'speedColorWarning': _colorIntToHex(theme.speedColorWarning),
      'speedColorCritical': _colorIntToHex(theme.speedColorCritical),
      if (rideModeState != null) ...{
        'carProfile': {
          'warningThresholdKmh': rideModeState.carProfile.warningThresholdKmh,
          'criticalThresholdKmh': rideModeState.carProfile.criticalThresholdKmh,
          'maxSpeedKmh': rideModeState.carProfile.maxSpeedKmh,
          'maxSpeedMph': rideModeState.carProfile.maxSpeedMph,
        },
        'motorbikeProfile': {
          'warningThresholdKmh': rideModeState.motorbikeProfile.warningThresholdKmh,
          'criticalThresholdKmh': rideModeState.motorbikeProfile.criticalThresholdKmh,
          'maxSpeedKmh': rideModeState.motorbikeProfile.maxSpeedKmh,
          'maxSpeedMph': rideModeState.motorbikeProfile.maxSpeedMph,
        },
      },
    };
    if (targetCompanionId != null) {
      await _sendEncryptedJsonToCompanion(
        companionDeviceId: targetCompanionId,
        type: 'ODOMETER_AND_SETTINGS',
        data: data,
      );
    } else {
      await _broadcastEncrypted('ODOMETER_AND_SETTINGS', data);
    }
  }

  Future<void> broadcastTripUpsert(TripRecord trip) async {
    if (trip.syncUuid == null || trip.syncUuid!.isEmpty) {
      await IsarService.instance.saveTrip(trip);
    }
    await _broadcastEncrypted('TRIP_UPSERT', _tripToWireMap(trip));
  }

  Future<void> broadcastTripDeleted(String syncUuid) async {
    await _broadcastEncrypted('TRIP_DELETED', {
      'syncUuid': syncUuid,
      'deletedAtMs': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<void> broadcastLiveTelemetry({
    required bool isRecording,
    required bool isPaused,
    required String rideMode,
    required double speedKmh,
    required double displaySpeedKmh,
    required double tripDistanceKm,
    required int movingSeconds,
    required double headingDeg,
    required double latitude,
    required double longitude,
    required bool isGpsLocked,
    required double altitudeMeters,
    RoutePoint? latestRoutePoint,
    bool force = false,
    bool? ephemeralOnly,
  }) async {
    if (_connectionState != SyncConnectionState.connected) return;
    final now = DateTime.now();
    if (!force && now.difference(_lastLivePush).inMilliseconds < 1000) return;
    _lastLivePush = now;

    await _broadcastEncrypted(
      'LIVE_TELEMETRY',
      {
        'isRecording': isRecording,
        'isPaused': isPaused,
        'rideMode': rideMode,
        'speedKmh': speedKmh,
        'displaySpeedKmh': displaySpeedKmh,
        'tripDistanceKm': tripDistanceKm,
        'movingSeconds': movingSeconds,
        'headingDeg': headingDeg,
        'latitude': latitude,
        'longitude': longitude,
        'isGpsLocked': isGpsLocked,
        'altitudeMeters': altitudeMeters,
        if (latestRoutePoint != null) 'latestRoutePoint': latestRoutePoint.toJson(),
      },
      // Stop signals (isRecording == false) are sent durably so Web always clears Live View
      ephemeralOnly: ephemeralOnly ?? isRecording,
    );
  }

  Future<void> revokeCompanion(String companionDeviceId) async {
    final path = '/v1/devices/companions/$companionDeviceId';
    try {
      final headers = await _signedHeaders('DELETE', path, const []);
      await http.delete(Uri.parse('$_gatewayUrl$path'), headers: headers);
    } catch (e) {
      debugPrint('Remote revoke failed (removing locally): $e');
    }
    await IdentityKeyStore.instance.removeCompanion(companionDeviceId);
    final remaining = await IdentityKeyStore.instance.loadCompanions();
    _companionsController.add(remaining);
    if (remaining.isEmpty) {
      await disconnect();
    }
  }

  Future<void> revokeAllCompanions() async {
    const path = '/v1/devices/companions';
    try {
      final headers = await _signedHeaders('DELETE', path, const []);
      await http.delete(Uri.parse('$_gatewayUrl$path'), headers: headers);
    } catch (_) {}
    await IdentityKeyStore.instance.clearAllCompanions();
    _companionsController.add(const []);
    await disconnect();
  }

  Future<void> _broadcastEncrypted(
    String type,
    Map<String, dynamic> data, {
    bool ephemeralOnly = false,
  }) async {
    if (_connectionState != SyncConnectionState.connected) return;
    final companions = await IdentityKeyStore.instance.loadCompanions();
    for (final c in companions) {
      await _sendEncryptedJsonToCompanion(
        companionDeviceId: c.companionDeviceId,
        type: type,
        data: data,
        ephemeralOnly: ephemeralOnly,
      );
    }
  }

  Future<void> _sendEncryptedJsonToCompanion({
    required String companionDeviceId,
    required String type,
    required Map<String, dynamic> data,
    bool ephemeralOnly = false,
  }) {
    return _enqueueSend(() async {
      final identity = await IdentityKeyStore.instance.getOrCreateIdentity();
      final ratchet = await IdentityKeyStore.instance.loadRatchetSession(companionDeviceId);
      if (ratchet == null) return;

      final msgId = _uuid.v4();
      final plaintext = Uint8List.fromList(utf8.encode(jsonEncode({'type': type, 'data': data})));
      final enc = await ratchet.encrypt(
        plaintext,
        (hdr) => DoubleRatchetSession.buildEnvelopeAD(
          identity.primaryDeviceId,
          companionDeviceId,
          msgId,
          hdr,
        ),
      );
      await IdentityKeyStore.instance.saveRatchetSession(companionDeviceId, ratchet);

      _sendFrame('ENCRYPTED_ENVELOPE', {
        'msgId': msgId,
        'senderId': identity.primaryDeviceId,
        'recipientId': companionDeviceId,
        'ephemeralOnly': ephemeralOnly,
        'header': enc.header.toJson(),
        'ciphertext': base64Encode(enc.ciphertext),
        'sentAtMs': DateTime.now().millisecondsSinceEpoch,
      });
    });
  }

  Future<void> _handleIncomingCompanionEnvelope(Map<String, dynamic> env) async {
    final senderId = env['senderId'] as String?;
    final recipientId = env['recipientId'] as String?;
    final msgId = env['msgId'] as String?;
    final headerMap = env['header'] as Map<String, dynamic>?;
    final ctB64 = env['ciphertext'] as String?;
    if (senderId == null || recipientId == null || msgId == null || headerMap == null || ctB64 == null) {
      return;
    }

    final ratchet = await IdentityKeyStore.instance.loadRatchetSession(senderId);
    if (ratchet == null) return;

    try {
      final header = RatchetHeader.fromJson(headerMap);
      final plainBytes = await ratchet.decrypt(
        header,
        Uint8List.fromList(base64Decode(ctB64)),
        (hdr) => DoubleRatchetSession.buildEnvelopeAD(senderId, recipientId, msgId, hdr),
      );
      await IdentityKeyStore.instance.saveRatchetSession(senderId, ratchet);

      final decoded = jsonDecode(utf8.decode(plainBytes)) as Map<String, dynamic>;
      final cmdType = decoded['type'] as String?;
      final data = (decoded['data'] as Map<String, dynamic>?) ?? const {};

      await _executeWebCommand(senderId, cmdType, data);
      _sendFrame('DELIVERY_ACK', {'msgId': msgId});
    } catch (e) {
      debugPrint('Failed decrypting companion command: $e');
    }
  }

  Future<void> _executeWebCommand(
    String companionId,
    String? type,
    Map<String, dynamic> data,
  ) async {
    final commandId = (data['commandId'] as String?) ?? '';
    final syncUuid = (data['syncUuid'] as String?) ?? '';

    switch (type) {
      case 'CMD_TRIP_RENAME':
        final newTitle = (data['newTitle'] as String?)?.trim() ?? '';
        final trip = await IsarService.instance.getTripBySyncUuid(syncUuid);
        if (trip != null && newTitle.isNotEmpty) {
          trip.title = newTitle;
          await IsarService.instance.saveTrip(trip);
          await broadcastTripUpsert(trip);
          await _sendEncryptedJsonToCompanion(
            companionDeviceId: companionId,
            type: 'CMD_ACK',
            data: {'commandId': commandId, 'status': 'applied', 'syncUuid': syncUuid},
          );
        }
        break;

      case 'CMD_TRIP_DELETE':
        final trip = await IsarService.instance.getTripBySyncUuid(syncUuid);
        if (trip != null) {
          await IsarService.instance.deleteTrip(trip.id);
          await broadcastTripDeleted(syncUuid);
          await _sendEncryptedJsonToCompanion(
            companionDeviceId: companionId,
            type: 'CMD_ACK',
            data: {'commandId': commandId, 'status': 'applied', 'syncUuid': syncUuid},
          );
        }
        break;

      case 'CMD_REQUEST_RESYNC':
        await sendInitialHistoryToCompanion(companionId);
        break;
    }
  }

  Map<String, dynamic> _tripToWireMap(TripRecord trip) => {
        'syncUuid': trip.syncUuid,
        'title': trip.title,
        'rideMode': trip.resolvedRideMode.name,
        'startTimeMs': trip.startTime.millisecondsSinceEpoch,
        'endTimeMs': trip.endTime?.millisecondsSinceEpoch,
        'distanceKm': trip.distanceKm,
        'topSpeedKmh': trip.topSpeedKmh,
        'avgSpeedKmh': trip.avgSpeedKmh,
        'durationSeconds': trip.durationSeconds,
        'movingDurationSeconds': trip.movingDurationSeconds,
        'pauseDurationSeconds': trip.pauseDurationSeconds,
        'isCompleted': trip.isCompleted,
        'events': trip.events.map((e) => e.toJson()).toList(),
        'routePoints': trip.routePoints.map((p) => p.toJson()).toList(),
      };
}
