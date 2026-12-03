import 'dart:convert';
import 'dart:typed_data';

import 'package:cryptography/cryptography.dart';

/// Cleartext Signal Double Ratchet header (authenticated via AES-256-GCM AD).
class RatchetHeader {
  final String dhPub; // base64 std X25519 public key
  final int pn;
  final int n;

  const RatchetHeader({
    required this.dhPub,
    required this.pn,
    required this.n,
  });

  Map<String, dynamic> toJson() => {
        'dhPub': dhPub,
        'pn': pn,
        'n': n,
      };

  factory RatchetHeader.fromJson(Map<String, dynamic> json) => RatchetHeader(
        dhPub: json['dhPub'] as String,
        pn: (json['pn'] as num).toInt(),
        n: (json['n'] as num).toInt(),
      );
}

class RatchetEncryptedMessage {
  final RatchetHeader header;
  final Uint8List ciphertext; // cipherText || 16-byte GCM MAC tag

  const RatchetEncryptedMessage({
    required this.header,
    required this.ciphertext,
  });
}

/// Pure Dart Signal Double Ratchet engine (X25519 + HKDF-SHA256 + AES-256-GCM).
/// Byte-for-byte wire-compatible with `odo_hud_portal/web/src/crypto/doubleRatchet.ts`.
class DoubleRatchetSession {
  static final _x25519 = X25519();
  static final _hmacSha256 = Hmac.sha256();
  static final _aesGcm = AesGcm.with256bits();

  static final _zeroSalt32 = Uint8List(32);
  static final _infoInitRoot = utf8.encode('OdoHUD-DR-v1-InitRoot');
  static final _infoRootStep = utf8.encode('OdoHUD-DR-v1-RootStep');
  static final _infoAead = utf8.encode('OdoHUD-DR-v1-AEAD');
  static const int _maxSkip = 256;

  SimpleKeyPairData _dhs;
  Uint8List? _dhr;
  Uint8List _rk;
  Uint8List? _cks;
  Uint8List? _ckr;
  int _ns;
  int _nr;
  int _pn;
  final Map<String, Uint8List> _skipped;

  DoubleRatchetSession._({
    required SimpleKeyPairData dhs,
    required Uint8List? dhr,
    required Uint8List rk,
    required Uint8List? cks,
    required Uint8List? ckr,
    required int ns,
    required int nr,
    required int pn,
    Map<String, Uint8List>? skipped,
  })  : _dhs = dhs,
        _dhr = dhr,
        _rk = rk,
        _cks = cks,
        _ckr = ckr,
        _ns = ns,
        _nr = nr,
        _pn = pn,
        _skipped = skipped ?? <String, Uint8List>{};

  static Uint8List buildEnvelopeAD(
    String senderId,
    String recipientId,
    String msgId,
    RatchetHeader header,
  ) {
    return Uint8List.fromList(
      utf8.encode(
        'ODOHUD_ENV_V1|$senderId|$recipientId|$msgId|${header.dhPub}|${header.pn}|${header.n}',
      ),
    );
  }

  static Future<Uint8List> x25519SharedSecret(
    SimpleKeyPairData localKeyPair,
    Uint8List remotePubBytes,
  ) async {
    final shared = await _x25519.sharedSecretKey(
      keyPair: localKeyPair,
      remotePublicKey: SimplePublicKey(remotePubBytes, type: KeyPairType.x25519),
    );
    return Uint8List.fromList(await shared.extractBytes());
  }

  static Future<SimpleKeyPairData> generateX25519KeyPair() async {
    final kp = await _x25519.newKeyPair();
    return kp.extract();
  }

  static Future<SimpleKeyPairData> x25519FromSeed(Uint8List seed32) async {
    final kp = await _x25519.newKeyPairFromSeed(seed32);
    return kp.extract();
  }

  static Future<Uint8List> deriveInitialRootKey(
    Uint8List dh1,
    Uint8List dh2,
  ) async {
    final ikm = Uint8List(dh1.length + dh2.length)
      ..setAll(0, dh1)
      ..setAll(dh1.length, dh2);
    final hkdf = Hkdf(hmac: _hmacSha256, outputLength: 32);
    final key = await hkdf.deriveKey(
      secretKey: SecretKey(ikm),
      nonce: _zeroSalt32,
      info: _infoInitRoot,
    );
    return Uint8List.fromList(await key.extractBytes());
  }

  static Future<(Uint8List nextRK, Uint8List nextCK)> _kdfRK(
    Uint8List rk,
    Uint8List dhOut,
  ) async {
    final hkdf = Hkdf(hmac: _hmacSha256, outputLength: 64);
    final outKey = await hkdf.deriveKey(
      secretKey: SecretKey(dhOut),
      nonce: rk,
      info: _infoRootStep,
    );
    final out = Uint8List.fromList(await outKey.extractBytes());
    return (
      Uint8List.sublistView(out, 0, 32),
      Uint8List.sublistView(out, 32, 64),
    );
  }

  static Future<(Uint8List nextCK, Uint8List mk)> _kdfCK(Uint8List ck) async {
    final mkMac = await _hmacSha256.calculateMac(
      const [0x01],
      secretKey: SecretKey(ck),
    );
    final nextCkMac = await _hmacSha256.calculateMac(
      const [0x02],
      secretKey: SecretKey(ck),
    );
    return (
      Uint8List.fromList(nextCkMac.bytes),
      Uint8List.fromList(mkMac.bytes),
    );
  }

  static Future<Uint8List> _encryptAead(
    Uint8List mk,
    Uint8List plaintext,
    Uint8List ad,
  ) async {
    final hkdf = Hkdf(hmac: _hmacSha256, outputLength: 44);
    final matKey = await hkdf.deriveKey(
      secretKey: SecretKey(mk),
      nonce: _zeroSalt32,
      info: _infoAead,
    );
    final mat = Uint8List.fromList(await matKey.extractBytes());
    final aesKey = SecretKey(mat.sublist(0, 32));
    final nonce = mat.sublist(32, 44);

    final box = await _aesGcm.encrypt(
      plaintext,
      secretKey: aesKey,
      nonce: nonce,
      aad: ad,
    );
    final combined = Uint8List(box.cipherText.length + box.mac.bytes.length)
      ..setAll(0, box.cipherText)
      ..setAll(box.cipherText.length, box.mac.bytes);
    return combined;
  }

  static Future<Uint8List> _decryptAead(
    Uint8List mk,
    Uint8List combinedCiphertext,
    Uint8List ad,
  ) async {
    if (combinedCiphertext.length < 16) {
      throw StateError('Ciphertext too short for AES-GCM MAC tag');
    }
    final hkdf = Hkdf(hmac: _hmacSha256, outputLength: 44);
    final matKey = await hkdf.deriveKey(
      secretKey: SecretKey(mk),
      nonce: _zeroSalt32,
      info: _infoAead,
    );
    final mat = Uint8List.fromList(await matKey.extractBytes());
    final aesKey = SecretKey(mat.sublist(0, 32));
    final nonce = mat.sublist(32, 44);

    final ctLen = combinedCiphertext.length - 16;
    final box = SecretBox(
      combinedCiphertext.sublist(0, ctLen),
      nonce: nonce,
      mac: Mac(combinedCiphertext.sublist(ctLen)),
    );
    final plain = await _aesGcm.decrypt(box, secretKey: aesKey, aad: ad);
    return Uint8List.fromList(plain);
  }

  static Future<DoubleRatchetSession> initSender(
    Uint8List rk0,
    Uint8List remoteDhPub, {
    SimpleKeyPairData? dhsOverride,
  }) async {
    final dhs = dhsOverride ?? await generateX25519KeyPair();
    final dhOut = await x25519SharedSecret(dhs, remoteDhPub);
    final (nextRK, nextCK) = await _kdfRK(rk0, dhOut);
    return DoubleRatchetSession._(
      dhs: dhs,
      dhr: Uint8List.fromList(remoteDhPub),
      rk: nextRK,
      cks: nextCK,
      ckr: null,
      ns: 0,
      nr: 0,
      pn: 0,
    );
  }

  static DoubleRatchetSession initReceiver(
    Uint8List rk0,
    SimpleKeyPairData localDhKeyPair,
  ) {
    return DoubleRatchetSession._(
      dhs: localDhKeyPair,
      dhr: null,
      rk: Uint8List.fromList(rk0),
      cks: null,
      ckr: null,
      ns: 0,
      nr: 0,
      pn: 0,
    );
  }

  Future<RatchetEncryptedMessage> encrypt(
    Uint8List plaintext,
    Uint8List Function(RatchetHeader header) adBuilder,
  ) async {
    if (_cks == null) {
      throw StateError('DoubleRatchetSession cannot encrypt before sending chain is initialized');
    }
    final (nextCK, mk) = await _kdfCK(_cks!);
    _cks = nextCK;
    final header = RatchetHeader(
      dhPub: base64Encode(_dhs.publicKey.bytes),
      pn: _pn,
      n: _ns,
    );
    _ns += 1;
    final ct = await _encryptAead(mk, plaintext, adBuilder(header));
    return RatchetEncryptedMessage(header: header, ciphertext: ct);
  }

  Future<Uint8List> decrypt(
    RatchetHeader header,
    Uint8List ciphertext,
    Uint8List Function(RatchetHeader header) adBuilder,
  ) async {
    final skippedKeyId = '${header.dhPub}:${header.n}';
    final skippedMk = _skipped.remove(skippedKeyId);
    if (skippedMk != null) {
      return _decryptAead(skippedMk, ciphertext, adBuilder(header));
    }

    final currentDhrB64 = _dhr != null ? base64Encode(_dhr!) : null;
    if (header.dhPub != currentDhrB64) {
      await _skipMessageKeys(header.pn);
      await _dhRatchet(Uint8List.fromList(base64Decode(header.dhPub)));
    }

    await _skipMessageKeys(header.n);
    if (_ckr == null) {
      throw StateError('Missing receiving chain key');
    }
    final (nextCK, mk) = await _kdfCK(_ckr!);
    _ckr = nextCK;
    _nr += 1;
    return _decryptAead(mk, ciphertext, adBuilder(header));
  }

  Future<void> _skipMessageKeys(int until) async {
    if (_ckr == null || _dhr == null) return;
    if (_nr + _maxSkip < until) {
      throw StateError('Too many skipped messages in Double Ratchet');
    }
    final dhrB64 = base64Encode(_dhr!);
    while (_nr < until) {
      final (nextCK, mk) = await _kdfCK(_ckr!);
      _ckr = nextCK;
      _skipped['$dhrB64:$_nr'] = mk;
      if (_skipped.length > _maxSkip) {
        _skipped.remove(_skipped.keys.first);
      }
      _nr += 1;
    }
  }

  Future<void> _dhRatchet(Uint8List remoteDhPub) async {
    _pn = _ns;
    _ns = 0;
    _nr = 0;
    _dhr = remoteDhPub;

    final dhRecv = await x25519SharedSecret(_dhs, _dhr!);
    final (rk1, ckr) = await _kdfRK(_rk, dhRecv);
    _rk = rk1;
    _ckr = ckr;

    _dhs = await generateX25519KeyPair();
    final dhSend = await x25519SharedSecret(_dhs, _dhr!);
    final (rk2, cks) = await _kdfRK(_rk, dhSend);
    _rk = rk2;
    _cks = cks;
  }

  Map<String, dynamic> serialize() => {
        'dhsPub': base64Encode(_dhs.publicKey.bytes),
        'dhsPriv': base64Encode(_dhs.bytes),
        'dhrPub': _dhr != null ? base64Encode(_dhr!) : null,
        'rk': base64Encode(_rk),
        'cks': _cks != null ? base64Encode(_cks!) : null,
        'ckr': _ckr != null ? base64Encode(_ckr!) : null,
        'ns': _ns,
        'nr': _nr,
        'pn': _pn,
        'skipped': _skipped.map((k, v) => MapEntry(k, base64Encode(v))),
      };

  static Future<DoubleRatchetSession> deserialize(Map<String, dynamic> json) async {
    final privBytes = Uint8List.fromList(base64Decode(json['dhsPriv'] as String));
    final dhs = await x25519FromSeed(privBytes);
    final skippedRaw = (json['skipped'] as Map<String, dynamic>?) ?? const {};
    final skipped = skippedRaw.map(
      (k, v) => MapEntry(k, Uint8List.fromList(base64Decode(v as String))),
    );
    return DoubleRatchetSession._(
      dhs: dhs,
      dhr: json['dhrPub'] != null ? Uint8List.fromList(base64Decode(json['dhrPub'] as String)) : null,
      rk: Uint8List.fromList(base64Decode(json['rk'] as String)),
      cks: json['cks'] != null ? Uint8List.fromList(base64Decode(json['cks'] as String)) : null,
      ckr: json['ckr'] != null ? Uint8List.fromList(base64Decode(json['ckr'] as String)) : null,
      ns: (json['ns'] as num).toInt(),
      nr: (json['nr'] as num).toInt(),
      pn: (json['pn'] as num).toInt(),
      skipped: skipped,
    );
  }
}
