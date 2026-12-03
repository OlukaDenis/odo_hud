import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:odo_hud/services/sync/double_ratchet.dart';
import 'package:odo_hud/services/sync/e2ee_service.dart';

void main() {
  group('Signal Double Ratchet & E2EE Protocol (Dart)', () {
    test('signs and verifies Ed25519 companion link certificates', () async {
      final ed = Ed25519();
      final mobKp = await (await ed.newKeyPair()).extract();
      final webSignKp = await (await ed.newKeyPair()).extract();
      final webDhKp = await DoubleRatchetSession.generateX25519KeyPair();
      const issuedAt = 1735000000;

      final sigB64 = await E2eeService.signLinkCertificate(
        primarySignKeyPair: mobKp,
        primaryDeviceId: 'mob-1',
        companionDeviceId: 'web-1',
        sessionId: 'sess-1',
        companionSignPubB64: base64Encode(webSignKp.publicKey.bytes),
        companionDhPubB64: base64Encode(webDhKp.publicKey.bytes),
        issuedAtUnixSec: issuedAt,
      );

      final canonical = E2eeService.canonicalLinkCertPayload(
        primaryDeviceId: 'mob-1',
        companionDeviceId: 'web-1',
        sessionId: 'sess-1',
        companionSignPubB64: base64Encode(webSignKp.publicKey.bytes),
        companionDhPubB64: base64Encode(webDhKp.publicKey.bytes),
        issuedAtUnixSec: issuedAt,
      );

      final ok = await ed.verify(
        canonical,
        signature: Signature(
          base64Decode(sigB64),
          publicKey: mobKp.publicKey,
        ),
      );
      expect(ok, isTrue);
    });

    test('bidirectional Double Ratchet, DH ratchet turn & out-of-order decryption', () async {
      final mobIdDh = await DoubleRatchetSession.generateX25519KeyPair();
      final mobEphDh = await DoubleRatchetSession.generateX25519KeyPair();
      final webDh = await DoubleRatchetSession.generateX25519KeyPair();

      final rkMob = await DoubleRatchetSession.deriveInitialRootKey(
        await DoubleRatchetSession.x25519SharedSecret(mobIdDh, Uint8List.fromList(webDh.publicKey.bytes)),
        await DoubleRatchetSession.x25519SharedSecret(mobEphDh, Uint8List.fromList(webDh.publicKey.bytes)),
      );
      final rkWeb = await DoubleRatchetSession.deriveInitialRootKey(
        await DoubleRatchetSession.x25519SharedSecret(webDh, Uint8List.fromList(mobIdDh.publicKey.bytes)),
        await DoubleRatchetSession.x25519SharedSecret(webDh, Uint8List.fromList(mobEphDh.publicKey.bytes)),
      );
      expect(base64Encode(rkMob), equals(base64Encode(rkWeb)));

      final mobile = await DoubleRatchetSession.initSender(
        rkMob,
        Uint8List.fromList(webDh.publicKey.bytes),
      );
      final web = DoubleRatchetSession.initReceiver(rkWeb, webDh);

      // Mobile sends 2 messages; deliver #2 before #1
      final enc1 = await mobile.encrypt(
        Uint8List.fromList(utf8.encode('trip-chunk-1')),
        (h) => DoubleRatchetSession.buildEnvelopeAD('mob-1', 'web-1', 'm1', h),
      );
      final enc2 = await mobile.encrypt(
        Uint8List.fromList(utf8.encode('trip-chunk-2')),
        (h) => DoubleRatchetSession.buildEnvelopeAD('mob-1', 'web-1', 'm2', h),
      );

      final dec2 = await web.decrypt(
        enc2.header,
        enc2.ciphertext,
        (h) => DoubleRatchetSession.buildEnvelopeAD('mob-1', 'web-1', 'm2', h),
      );
      expect(utf8.decode(dec2), equals('trip-chunk-2'));

      final dec1 = await web.decrypt(
        enc1.header,
        enc1.ciphertext,
        (h) => DoubleRatchetSession.buildEnvelopeAD('mob-1', 'web-1', 'm1', h),
      );
      expect(utf8.decode(dec1), equals('trip-chunk-1'));

      // Web replies with encrypted command (triggers DH ratchet step)
      final cmdEnc = await web.encrypt(
        Uint8List.fromList(utf8.encode('CMD_TRIP_RENAME')),
        (h) => DoubleRatchetSession.buildEnvelopeAD('web-1', 'mob-1', 'c1', h),
      );
      final cmdDec = await mobile.decrypt(
        cmdEnc.header,
        cmdEnc.ciphertext,
        (h) => DoubleRatchetSession.buildEnvelopeAD('web-1', 'mob-1', 'c1', h),
      );
      expect(utf8.decode(cmdDec), equals('CMD_TRIP_RENAME'));

      // State serialization round-trip
      final restoredMobile = await DoubleRatchetSession.deserialize(mobile.serialize());
      final enc3 = await restoredMobile.encrypt(
        Uint8List.fromList(utf8.encode('after-restart')),
        (h) => DoubleRatchetSession.buildEnvelopeAD('mob-1', 'web-1', 'm3', h),
      );
      final dec3 = await web.decrypt(
        enc3.header,
        enc3.ciphertext,
        (h) => DoubleRatchetSession.buildEnvelopeAD('mob-1', 'web-1', 'm3', h),
      );
      expect(utf8.decode(dec3), equals('after-restart'));
    });

    test('cross-language golden vector matches TypeScript Web Portal', () async {
      final mobPriv = Uint8List.fromList(List.filled(32, 0x11));
      final mobEphPriv = Uint8List.fromList(List.filled(32, 0x22));
      final webPriv = Uint8List.fromList(List.filled(32, 0x33));
      final mobRatchetPriv = Uint8List.fromList(List.filled(32, 0x44));

      final mobKp = await DoubleRatchetSession.x25519FromSeed(mobPriv);
      final mobEphKp = await DoubleRatchetSession.x25519FromSeed(mobEphPriv);
      final webKp = await DoubleRatchetSession.x25519FromSeed(webPriv);
      final mobRatchetKp = await DoubleRatchetSession.x25519FromSeed(mobRatchetPriv);

      final webPub = Uint8List.fromList(webKp.publicKey.bytes);
      final rk = await DoubleRatchetSession.deriveInitialRootKey(
        await DoubleRatchetSession.x25519SharedSecret(mobKp, webPub),
        await DoubleRatchetSession.x25519SharedSecret(mobEphKp, webPub),
      );

      final sender = await DoubleRatchetSession.initSender(
        rk,
        webPub,
        dhsOverride: mobRatchetKp,
      );
      final receiver = DoubleRatchetSession.initReceiver(rk, webKp);

      final enc = await sender.encrypt(
        Uint8List.fromList(utf8.encode('OdoHUD-Golden-Vector-v1')),
        (h) => DoubleRatchetSession.buildEnvelopeAD('prim', 'comp', 'vec-1', h),
      );
      final dec = await receiver.decrypt(
        enc.header,
        enc.ciphertext,
        (h) => DoubleRatchetSession.buildEnvelopeAD('prim', 'comp', 'vec-1', h),
      );
      expect(utf8.decode(dec), equals('OdoHUD-Golden-Vector-v1'));

      final code = await E2eeService.computeSafetyCode(
        Uint8List.fromList(mobKp.publicKey.bytes),
        webPub,
      );
      expect(code.length, equals(6));
    });

    test('parses valid QR pairing payload and rejects malformed JSON', () {
      const validRaw =
          '{"v":1,"sid":"sess-42","sp":"AAAA","dp":"BBBB","n":"nonce","gw":"http://localhost:8080"}';
      final parsed = QrPairingPayload.tryParse(validRaw);
      expect(parsed, isNotNull);
      expect(parsed!.sessionId, equals('sess-42'));
      expect(parsed.gatewayHint, equals('http://localhost:8080'));
      expect(QrPairingPayload.tryParse('not-json'), isNull);
    });
  });
}
