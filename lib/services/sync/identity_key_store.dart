import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:uuid/uuid.dart';

import 'double_ratchet.dart';

class MobileIdentity {
  final String primaryDeviceId;
  final SimpleKeyPairData signKeyPair; // Ed25519
  final SimpleKeyPairData dhKeyPair;   // X25519

  const MobileIdentity({
    required this.primaryDeviceId,
    required this.signKeyPair,
    required this.dhKeyPair,
  });

  String get signPubB64 => base64Encode(signKeyPair.publicKey.bytes);
  String get dhPubB64 => base64Encode(dhKeyPair.publicKey.bytes);
}

class LinkedCompanionRecord {
  final String companionDeviceId;
  final String deviceName;
  final String companionSignPubB64;
  final String companionDhPubB64;
  final int linkedAtMs;
  final int lastSeenMs;

  const LinkedCompanionRecord({
    required this.companionDeviceId,
    required this.deviceName,
    required this.companionSignPubB64,
    required this.companionDhPubB64,
    required this.linkedAtMs,
    required this.lastSeenMs,
  });

  Map<String, dynamic> toJson() => {
        'companionDeviceId': companionDeviceId,
        'deviceName': deviceName,
        'companionSignPubB64': companionSignPubB64,
        'companionDhPubB64': companionDhPubB64,
        'linkedAtMs': linkedAtMs,
        'lastSeenMs': lastSeenMs,
      };

  factory LinkedCompanionRecord.fromJson(Map<String, dynamic> j) =>
      LinkedCompanionRecord(
        companionDeviceId: j['companionDeviceId'] as String,
        deviceName: (j['deviceName'] as String?) ?? 'Web Browser',
        companionSignPubB64: (j['companionSignPubB64'] as String?) ?? '',
        companionDhPubB64: (j['companionDhPubB64'] as String?) ?? '',
        linkedAtMs: (j['linkedAtMs'] as num?)?.toInt() ?? 0,
        lastSeenMs: (j['lastSeenMs'] as num?)?.toInt() ?? 0,
      );
}

/// Hardware-backed secure storage for OdoHUD's master Ed25519/X25519 identity
/// and per-companion Signal Double Ratchet states (Android Keystore / iOS Keychain).
class IdentityKeyStore {
  IdentityKeyStore._();
  static final IdentityKeyStore instance = IdentityKeyStore._();

  static const _storage = FlutterSecureStorage();
  static const _keyIdentity = 'odohud_master_identity_v1';
  static const _keyCompanions = 'odohud_linked_companions_v1';
  static const _ratchetPrefix = 'odohud_ratchet_v1_';
  static const _uuid = Uuid();

  MobileIdentity? _cachedIdentity;

  Future<MobileIdentity> getOrCreateIdentity() async {
    if (_cachedIdentity != null) return _cachedIdentity!;

    final raw = await _storage.read(key: _keyIdentity);
    if (raw != null && raw.isNotEmpty) {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final signSeed = Uint8List.fromList(base64Decode(map['signSeed'] as String));
      final dhSeed = Uint8List.fromList(base64Decode(map['dhSeed'] as String));
      final signKp = await Ed25519().newKeyPairFromSeed(signSeed);
      final dhKp = await X25519().newKeyPairFromSeed(dhSeed);
      _cachedIdentity = MobileIdentity(
        primaryDeviceId: map['primaryDeviceId'] as String,
        signKeyPair: await signKp.extract(),
        dhKeyPair: await dhKp.extract(),
      );
      return _cachedIdentity!;
    }

    // Generate brand-new master hardware identity on first launch
    final primaryDeviceId = _uuid.v4();
    final signKp = await (await Ed25519().newKeyPair()).extract();
    final dhKp = await (await X25519().newKeyPair()).extract();

    await _storage.write(
      key: _keyIdentity,
      value: jsonEncode({
        'primaryDeviceId': primaryDeviceId,
        'signSeed': base64Encode(signKp.bytes),
        'dhSeed': base64Encode(dhKp.bytes),
      }),
    );
    _cachedIdentity = MobileIdentity(
      primaryDeviceId: primaryDeviceId,
      signKeyPair: signKp,
      dhKeyPair: dhKp,
    );
    return _cachedIdentity!;
  }

  Future<List<LinkedCompanionRecord>> loadCompanions() async {
    final raw = await _storage.read(key: _keyCompanions);
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List<dynamic>;
    return list
        .map((e) => LinkedCompanionRecord.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> saveCompanion(LinkedCompanionRecord record) async {
    final list = await loadCompanions();
    list.removeWhere((c) => c.companionDeviceId == record.companionDeviceId);
    list.insert(0, record);
    await _storage.write(
      key: _keyCompanions,
      value: jsonEncode(list.map((c) => c.toJson()).toList()),
    );
  }

  Future<void> removeCompanion(String companionDeviceId) async {
    final list = await loadCompanions();
    list.removeWhere((c) => c.companionDeviceId == companionDeviceId);
    await _storage.write(
      key: _keyCompanions,
      value: jsonEncode(list.map((c) => c.toJson()).toList()),
    );
    await _storage.delete(key: '$_ratchetPrefix$companionDeviceId');
  }

  Future<void> clearAllCompanions() async {
    final list = await loadCompanions();
    for (final c in list) {
      await _storage.delete(key: '$_ratchetPrefix${c.companionDeviceId}');
    }
    await _storage.delete(key: _keyCompanions);
  }

  Future<void> saveRatchetSession(
    String companionDeviceId,
    DoubleRatchetSession session,
  ) async {
    await _storage.write(
      key: '$_ratchetPrefix$companionDeviceId',
      value: jsonEncode(session.serialize()),
    );
  }

  Future<DoubleRatchetSession?> loadRatchetSession(String companionDeviceId) async {
    final raw = await _storage.read(key: '$_ratchetPrefix$companionDeviceId');
    if (raw == null || raw.isEmpty) return null;
    return DoubleRatchetSession.deserialize(
      jsonDecode(raw) as Map<String, dynamic>,
    );
  }
}
