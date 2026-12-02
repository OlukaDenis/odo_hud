import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

class QrPairingPayload {
  final int version;
  final String sessionId;
  final String companionSignPubB64;
  final String companionDhPubB64;
  final String nonce;
  final String? gatewayHint;

  const QrPairingPayload({
    required this.version,
    required this.sessionId,
    required this.companionSignPubB64,
    required this.companionDhPubB64,
    required this.nonce,
    this.gatewayHint,
  });

  static QrPairingPayload? tryParse(String raw) {
    try {
      final map = jsonDecode(raw) as Map<String, dynamic>;
      final sid = map['sid'] as String?;
      final sp = map['sp'] as String?;
      final dp = map['dp'] as String?;
      final n = map['n'] as String?;
      if (sid == null || sp == null || dp == null || n == null) return null;
      return QrPairingPayload(
        version: (map['v'] as num?)?.toInt() ?? 1,
        sessionId: sid,
        companionSignPubB64: sp,
        companionDhPubB64: dp,
        nonce: n,
        gatewayHint: map['gw'] as String?,
      );
    } catch (_) {
      return null;
    }
  }
}

/// Cryptographic signing & verification helpers shared across Mobile, Go Gateway, and Web Portal.
class E2eeService {
  E2eeService._();

  static final _ed25519 = Ed25519();
  static final _sha256 = Sha256();

  static List<int> canonicalLinkCertPayload({
    required String primaryDeviceId,
    required String companionDeviceId,
    required String sessionId,
    required String companionSignPubB64,
    required String companionDhPubB64,
    required int issuedAtUnixSec,
  }) {
    final str = [
      'ODOHUD_LINK_CERT_V1',
      primaryDeviceId,
      companionDeviceId,
      sessionId,
      companionSignPubB64,
      companionDhPubB64,
      '$issuedAtUnixSec',
    ].join('|');
    return utf8.encode(str);
  }

  static Future<String> signLinkCertificate({
    required SimpleKeyPairData primarySignKeyPair,
    required String primaryDeviceId,
    required String companionDeviceId,
    required String sessionId,
    required String companionSignPubB64,
    required String companionDhPubB64,
    required int issuedAtUnixSec,
  }) async {
    final msg = canonicalLinkCertPayload(
      primaryDeviceId: primaryDeviceId,
      companionDeviceId: companionDeviceId,
      sessionId: sessionId,
      companionSignPubB64: companionSignPubB64,
      companionDhPubB64: companionDhPubB64,
      issuedAtUnixSec: issuedAtUnixSec,
    );
    final sig = await _ed25519.sign(msg, keyPair: primarySignKeyPair);
    return base64Encode(sig.bytes);
  }

  static Future<String> signWSAuth({
    required SimpleKeyPairData signKeyPair,
    required String deviceId,
    required String role,
    required String nonce,
  }) async {
    final msg = utf8.encode('ODOHUD_WS_AUTH_V1|$deviceId|$role|$nonce');
    final sig = await _ed25519.sign(msg, keyPair: signKeyPair);
    return base64Encode(sig.bytes);
  }

  static Future<String> signHTTPAuth({
    required SimpleKeyPairData signKeyPair,
    required String method,
    required String path,
    required int timestampUnixSec,
    required List<int> body,
  }) async {
    final hash = await _sha256.hash(body);
    final hex = hash.bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    final msg = utf8.encode(
      'ODOHUD_HTTP_AUTH_V1|${method.toUpperCase()}|$path|$timestampUnixSec|$hex',
    );
    final sig = await _ed25519.sign(msg, keyPair: signKeyPair);
    return base64Encode(sig.bytes);
  }

  /// Deterministic 6-digit safety code matching `web/src/crypto/keys.ts#computeSafetyCode`.
  static Future<String> computeSafetyCode(
    Uint8List signPub,
    Uint8List dhPub,
  ) async {
    final combined = Uint8List(signPub.length + dhPub.length)
      ..setAll(0, signPub)
      ..setAll(signPub.length, dhPub);
    final digest = await _sha256.hash(combined);
    final b = digest.bytes;
    final numVal =
        ((b[0] << 24) | (b[1] << 16) | (b[2] << 8) | b[3]) & 0xFFFFFFFF;
    return (numVal % 1000000).toString().padLeft(6, '0');
  }
}
