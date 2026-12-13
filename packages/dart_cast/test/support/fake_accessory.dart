import "dart:convert";
import "dart:io";
import "dart:typed_data";

import "package:cryptography/cryptography.dart";
import "package:dart_cast/dart_cast.dart";
import "package:http/http.dart" as http;
import "package:http/testing.dart";

final BigInt _n = BigInt.parse(
  "FFFFFFFFFFFFFFFFC90FDAA22168C234C4C6628B80DC1CD1"
  "29024E088A67CC74020BBEA63B139B22514A08798E3404DD"
  "EF9519B3CD3A431B302B0A6DF25F14374FE1356D6D51C245"
  "E485B576625E7EC6F44C42E9A637ED6B0BFF5CB6F406B7ED"
  "EE386BFB5A899FA5AE9F24117C4B1FE649286651ECE45B3D"
  "C2007CB8A163BF0598DA48361C55D39A69163FA8FD24CF5F"
  "83655D23DCA3AD961C62F356208552BB9ED529077096966D"
  "670C354E4ABC9804F1746C08CA18217C32905E462E36CE3B"
  "E39E772C180E86039B2783A2EC07A28FB5C55DF06F4C52C9"
  "DE2BCBF6955817183995497CEA956AE515D2261898FA0510"
  "15728E5A8AAAC42DAD33170D04507A33A85521ABDF1CBA64"
  "ECFB850458DBEF0A8AEA71575D060C7DB3970F85A6E1E4C7"
  "ABF5AE8CDB0933D71E8C94E04A25619DCEE3D2261AD2EE6B"
  "F12FFA06D98A0864D87602733EC86A64521F2B18177B200C"
  "BBE117577A615D6C770988C0BAD946E208E24FA074E5AB31"
  "43DB5BFCE0FD108E4B82D120A93AD2CAFFFFFFFFFFFFFFFF",
  radix: 16,
);
final BigInt _g = BigInt.from(5);

BigInt _big(List<int> b) {
  var r = BigInt.zero;
  for (final x in b) {
    r = (r << 8) | BigInt.from(x);
  }
  return r;
}

Uint8List _bytes(BigInt v, [int? len]) {
  var out = <int>[];
  var t = v;
  while (t > BigInt.zero) {
    out.insert(0, (t & BigInt.from(255)).toInt());
    t >>= 8;
  }
  if (out.isEmpty) out = [0];
  if (len != null) {
    while (out.length < len) {
      out.insert(0, 0);
    }
  }
  return Uint8List.fromList(out);
}

Future<Uint8List> _h(List<int> d) async =>
    Uint8List.fromList((await Sha512().hash(d)).bytes);

Future<Uint8List> hkdf(
  List<int> key,
  String salt,
  String info,
) async {
  final k = await Hkdf(hmac: Hmac(Sha512()), outputLength: 32).deriveKey(
    secretKey: SecretKey(key),
    nonce: utf8.encode(salt),
    info: utf8.encode(info),
  );
  return Uint8List.fromList(await k.extractBytes());
}

Uint8List nonce(String s) {
  final out = Uint8List(12);
  final b = utf8.encode(s);
  out.setRange(12 - b.length, 12, b);
  return out;
}

Future<Uint8List> seal(List<int> key, Uint8List n, List<int> pt) async {
  final box = await Chacha20.poly1305Aead().encrypt(
    pt,
    secretKey: SecretKey(key),
    nonce: n,
  );
  return Uint8List.fromList([...box.cipherText, ...box.mac.bytes]);
}

Future<Uint8List> open(List<int> key, Uint8List n, List<int> ct) async {
  final box = SecretBox(
    ct.sublist(0, ct.length - 16),
    nonce: n,
    mac: Mac(ct.sublist(ct.length - 16)),
  );
  return Uint8List.fromList(
    await Chacha20.poly1305Aead().decrypt(box, secretKey: SecretKey(key)),
  );
}

/// A software AirPlay receiver that speaks the server half of HAP pair-setup
/// and pair-verify, so the client code can be driven end to end.
class FakeAccessory {
  FakeAccessory({
    this.pin = "3939",
    this.deviceId = "11:22:33:44:55:66",
    this.failAtStep,
    this.errorCode = 2,
  });

  final String pin;
  final String deviceId;

  /// Reply to this pair-setup sequence number with a TLV error.
  int? failAtStep;
  int errorCode;

  /// Set after a successful SRP exchange.
  Uint8List? srpKey;

  /// Set after a successful pair-verify: the X25519 shared secret.
  Uint8List? verifySecret;

  /// Credentials the accessory stores for the paired controller.
  Uint8List? clientLtpk;
  String? clientId;

  SimpleKeyPair? _ltsk;
  SimplePublicKey? _ltpk;
  late Uint8List _salt;
  late BigInt _b;
  late BigInt _bPub;
  late BigInt _v;
  BigInt? _aPub;
  int setupCalls = 0;

  Future<SimplePublicKey> get ltpk async {
    _ltsk ??= await Ed25519().newKeyPair();
    return _ltpk ??= await _ltsk!.extractPublicKey();
  }

  Uint8List _err(int seq) => Tlv8.encode([
    (Tlv8.tagSeqNo, [seq]),
    (Tlv8.tagError, [errorCode]),
  ]);

  Future<Uint8List> handlePairSetup(Uint8List body) async {
    setupCalls++;
    final tlv = Tlv8.decode(body);
    final seq = tlv[Tlv8.tagSeqNo]!.first;
    if (failAtStep == seq) return _err(seq + 1);
    await ltpk;
    switch (seq) {
      case 1:
        _salt = Uint8List.fromList(List.generate(16, (i) => i + 1));
        final id = await _h(utf8.encode("Pair-Setup:$pin"));
        final x = _big(await _h([..._salt, ...id]));
        _v = _g.modPow(x, _n);
        _b = _big(List.generate(32, (i) => 100 + i));
        final k = _big(await _h([..._bytes(_n, 384), ..._bytes(_g, 384)]));
        _bPub = (k * _v + _g.modPow(_b, _n)) % _n;
        return Tlv8.encode([
          (Tlv8.tagSeqNo, [2]),
          (Tlv8.tagSalt, _salt),
          (Tlv8.tagPublicKey, _bytes(_bPub, 384)),
        ]);
      case 3:
        final a = _big(tlv[Tlv8.tagPublicKey]!);
        _aPub = a;
        final proof = tlv[Tlv8.tagProof]!;
        final u = _big(
          await _h([..._bytes(a, 384), ..._bytes(_bPub, 384)]),
        );
        final s = ((a * _v.modPow(u, _n)) % _n).modPow(_b, _n);
        final key = await _h(_bytes(s));
        final hN = _big(await _h(_bytes(_n)));
        final hg = _big(await _h(_bytes(_g)));
        final hI = _big(await _h(utf8.encode("Pair-Setup")));
        final expected = await _h([
          ..._bytes(hN ^ hg),
          ..._bytes(hI),
          ..._salt,
          ..._bytes(a),
          ..._bytes(_bPub),
          ...key,
        ]);
        if (!_eq(expected, proof)) return _err(4);
        srpKey = key;
        final m2 = await _h([..._bytes(a), ...proof, ...key]);
        return Tlv8.encode([
          (Tlv8.tagSeqNo, [4]),
          (Tlv8.tagProof, m2),
        ]);
      case 5:
        final key = srpKey!;
        final encKey = await hkdf(
          key,
          "Pair-Setup-Encrypt-Salt",
          "Pair-Setup-Encrypt-Info",
        );
        final sub = Tlv8.decode(
          await open(encKey, nonce("PS-Msg05"), tlv[Tlv8.tagEncryptedData]!),
        );
        final cid = sub[Tlv8.tagIdentifier]!;
        final cpk = sub[Tlv8.tagPublicKey]!;
        final signKey = await hkdf(
          key,
          "Pair-Setup-Controller-Sign-Salt",
          "Pair-Setup-Controller-Sign-Info",
        );
        final ok = await Ed25519().verify(
          [...signKey, ...cid, ...cpk],
          signature: Signature(
            sub[Tlv8.tagSignature]!,
            publicKey: SimplePublicKey(cpk, type: KeyPairType.ed25519),
          ),
        );
        if (!ok) return _err(6);
        clientId = utf8.decode(cid);
        clientLtpk = Uint8List.fromList(cpk);
        final accKey = await hkdf(
          key,
          "Pair-Setup-Accessory-Sign-Salt",
          "Pair-Setup-Accessory-Sign-Info",
        );
        final idBytes = utf8.encode(deviceId);
        final sig = await Ed25519().sign([
          ...accKey,
          ...idBytes,
          ..._ltpk!.bytes,
        ], keyPair: _ltsk!);
        final subOut = Tlv8.encode([
          (Tlv8.tagIdentifier, idBytes),
          (Tlv8.tagPublicKey, _ltpk!.bytes),
          (Tlv8.tagSignature, sig.bytes),
        ]);
        return Tlv8.encode([
          (Tlv8.tagSeqNo, [6]),
          (
            Tlv8.tagEncryptedData,
            await seal(encKey, nonce("PS-Msg06"), subOut),
          ),
        ]);
    }
    return _err(seq + 1);
  }

  Future<Uint8List> handlePairVerify(Uint8List body) async {
    final tlv = Tlv8.decode(body);
    final seq = tlv[Tlv8.tagSeqNo]!.first;
    if (seq == 1) {
      await ltpk;
      final clientEph = tlv[Tlv8.tagPublicKey]!;
      final x = X25519();
      final kp = await x.newKeyPair();
      final pub = await kp.extractPublicKey();
      final shared = await x.sharedSecretKey(
        keyPair: kp,
        remotePublicKey: SimplePublicKey(
          clientEph,
          type: KeyPairType.x25519,
        ),
      );
      verifySecret = Uint8List.fromList(await shared.extractBytes());
      _verifyKey = await hkdf(
        verifySecret!,
        "Pair-Verify-Encrypt-Salt",
        "Pair-Verify-Encrypt-Info",
      );
      _verifyClientEph = clientEph;
      _verifyPub = pub.bytes;
      final idBytes = utf8.encode(deviceId);
      final sig = await Ed25519().sign([
        ...pub.bytes,
        ...idBytes,
        ...clientEph,
      ], keyPair: _ltsk!);
      final sub = Tlv8.encode([
        (Tlv8.tagIdentifier, idBytes),
        (Tlv8.tagSignature, sig.bytes),
      ]);
      return Tlv8.encode([
        (Tlv8.tagSeqNo, [2]),
        (Tlv8.tagPublicKey, pub.bytes),
        (
          Tlv8.tagEncryptedData,
          await seal(_verifyKey!, nonce("PV-Msg02"), sub),
        ),
      ]);
    }
    if (seq == 3) {
      final sub = Tlv8.decode(
        await open(
          _verifyKey!,
          nonce("PV-Msg03"),
          tlv[Tlv8.tagEncryptedData]!,
        ),
      );
      final cid = sub[Tlv8.tagIdentifier]!;
      final ok = await Ed25519().verify(
        [..._verifyClientEph!, ...cid, ..._verifyPub!],
        signature: Signature(
          sub[Tlv8.tagSignature]!,
          publicKey: SimplePublicKey(
            clientLtpk ?? Uint8List(32),
            type: KeyPairType.ed25519,
          ),
        ),
      );
      if (!ok) return _err(4);
      return Tlv8.encode([
        (Tlv8.tagSeqNo, [4]),
      ]);
    }
    return _err(seq + 1);
  }

  Uint8List? _verifyKey;
  List<int>? _verifyClientEph;
  List<int>? _verifyPub;

  static bool _eq(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  /// A fresh Ed25519 key pair as (private seed, public key).
  static Future<(Uint8List, Uint8List)> newEd25519() async {
    final kp = await Ed25519().newKeyPair();
    return (
      Uint8List.fromList(await kp.extractPrivateKeyBytes()),
      Uint8List.fromList((await kp.extractPublicKey()).bytes),
    );
  }

  /// HAP credentials a client would hold after pairing with this accessory.
  Future<HapCredentials> credentialsFor({
    required Uint8List clientPrivate,
    required Uint8List clientPublic,
    required String id,
  }) async {
    final pk = await ltpk;
    clientLtpk = clientPublic;
    return HapCredentials(
      clientPrivateKey: clientPrivate,
      clientPublicKey: clientPublic,
      clientId: id,
      devicePublicKey: Uint8List.fromList(pk.bytes),
      deviceId: deviceId,
    );
  }

  /// An [http.Client] that routes pair-setup / pair-verify to this accessory.
  http.Client httpClient({int Function(String path)? statusFor}) {
    return MockClient((req) async {
      final status = statusFor?.call(req.url.path) ?? 200;
      if (status != 200) return http.Response("", status);
      if (req.url.path == "/pair-setup") {
        return http.Response.bytes(
          await handlePairSetup(Uint8List.fromList(req.bodyBytes)),
          200,
        );
      }
      if (req.url.path == "/pair-verify") {
        return http.Response.bytes(
          await handlePairVerify(Uint8List.fromList(req.bodyBytes)),
          200,
        );
      }
      return http.Response("", 200);
    });
  }
}

/// Serves HTTP requests for pair-setup / pair-verify over a real loopback
/// socket, one response per request.
class RawAccessoryServer {
  RawAccessoryServer(this.accessory);
  final FakeAccessory accessory;
  late ServerSocket server;
  final List<String> paths = [];
  int pinStartStatus = 200;
  bool dropFirstRequest = false;

  Future<void> start() async {
    server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    server.listen((s) {
      final buf = BytesBuilder();
      s.listen((data) async {
        buf.add(data);
        while (true) {
          final bytes = buf.toBytes();
          final end = _find(bytes);
          if (end < 0) return;
          final head = utf8.decode(bytes.sublist(0, end));
          final cl = int.parse(
            RegExp(
              r"content-length:\s*(\d+)",
              caseSensitive: false,
            ).firstMatch(head)!.group(1)!,
          );
          if (bytes.length < end + 4 + cl) return;
          final body = Uint8List.fromList(
            bytes.sublist(end + 4, end + 4 + cl),
          );
          buf.clear();
          buf.add(bytes.sublist(end + 4 + cl));
          final path = head.split(" ")[1];
          paths.add(path);
          Uint8List out;
          var status = 200;
          if (path == "/pair-pin-start") {
            status = pinStartStatus;
            out = Uint8List(0);
          } else if (path == "/pair-verify") {
            out = await accessory.handlePairVerify(body);
          } else {
            out = await accessory.handlePairSetup(body);
          }
          s.add(
            utf8.encode(
              "HTTP/1.1 $status OK\r\nContent-Length: ${out.length}\r\n\r\n",
            ),
          );
          s.add(out);
          await s.flush();
        }
      }, onError: (_) {});
    });
  }

  static int _find(Uint8List d) {
    for (var i = 0; i + 3 < d.length; i++) {
      if (d[i] == 13 && d[i + 1] == 10 && d[i + 2] == 13 && d[i + 3] == 10) {
        return i;
      }
    }
    return -1;
  }

  Future<void> close() => server.close();
}
