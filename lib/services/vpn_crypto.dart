import 'dart:convert';
import 'dart:typed_data';

import 'package:asn1lib/asn1lib.dart';
import 'package:crypto/crypto.dart';
import 'package:pointycastle/export.dart';

/// Crypto primitives used by the FlowVPN login / server-list endpoints.
///
/// The official client builds its request signature with MD5 + a ROT13-like
/// letter shift and encrypts the email/password with a bundled 1024-bit RSA
/// public key (`RSA/ECB/PKCS1Padding`). The values below are protocol details,
/// not user secrets.
class VpnCrypto {
  VpnCrypto._();

  static const String publicKeyBase64 =
      'MIGfMA0GCSqGSIb3DQEBAQUAA4GNADCBiQKBgQCpAXeU39E3vzEwWmskl8MqKb/R/'
      '2QVCmG5VZk0ZNHrjvSEIa3aJw1egjBo30UUY3PIaTHC4DwWNZSah1q790BLLCNzD1AI'
      'cKA+OGU/G8MWbqrf/7gaJSJ6WJo1BjnkisJ0FXd5UlYCQvhfsxwuHFnb5qK95wxJoO'
      'zh+wDJup0o/QIDAQAB';

  static final RSAPublicKey _publicKey = _parsePublicKey();

  static RSAPublicKey _parsePublicKey() {
    final der = base64.decode(publicKeyBase64);
    final spki = ASN1Parser(Uint8List.fromList(der)).nextObject() as ASN1Sequence;
    final bitString = spki.elements[1] as ASN1BitString;
    final rsa = ASN1Parser(Uint8List.fromList(bitString.stringValue))
        .nextObject() as ASN1Sequence;
    final modulus = (rsa.elements[0] as ASN1Integer).valueAsBigInteger;
    final exponent = (rsa.elements[1] as ASN1Integer).valueAsBigInteger;
    return RSAPublicKey(modulus, exponent);
  }

  static String md5Hex(String value) =>
      md5.convert(utf8.encode(value)).toString();

  /// The official `mdmore()` helper: shifts A-M / a-m forward 13 letters and
  /// N-Z / n-z backward 13 letters. Everything else is unchanged.
  static String shiftLetters(String value) {
    final out = StringBuffer();
    for (final unit in value.codeUnits) {
      if (unit >= 0x41 && unit <= 0x4D) {
        out.writeCharCode(unit + 13);
      } else if (unit >= 0x4E && unit <= 0x5A) {
        out.writeCharCode(unit - 13);
      } else if (unit >= 0x61 && unit <= 0x6D) {
        out.writeCharCode(unit + 13);
      } else if (unit >= 0x6E && unit <= 0x7A) {
        out.writeCharCode(unit - 13);
      } else {
        out.writeCharCode(unit);
      }
    }
    return out.toString();
  }

  /// `mdmore(md5((email + password + salt) with non-alphanumerics removed))`.
  static String loginDigest({
    required String email,
    required String password,
    required String salt,
  }) {
    final normalized =
        '$email$password$salt'.replaceAll(RegExp('[^a-zA-Z0-9]'), '').toUpperCase();
    return shiftLetters(md5Hex(normalized));
  }

  static String encryptByPublic(String plainText) {
    final cipher = PKCS1Encoding(RSAEngine())
      ..init(true, PublicKeyParameter<RSAPublicKey>(_publicKey));
    final input = Uint8List.fromList(utf8.encode(plainText));
    return base64.encode(cipher.process(input));
  }

  /// Reverses the server's `pe` field. The official client runs RSA
  /// "decrypt" with the bundled *public* key, which recovers the VPN password
  /// the server encoded with its private key.
  static String? decryptByPublic(String? cipherText) {
    if (cipherText == null || cipherText.trim().isEmpty) return null;
    try {
      final bytes = base64.decode(cipherText.trim());
      final input = ByteData.sublistView(Uint8List.fromList(bytes));
      final engine = PKCS1Encoding(RSAEngine())
        ..init(false, PublicKeyParameter<RSAPublicKey>(_publicKey));
      final out = <int>[];
      const blockSize = 128;
      for (var offset = 0; offset < input.lengthInBytes; offset += blockSize) {
        final end = (offset + blockSize).clamp(0, input.lengthInBytes);
        final chunk = Uint8List.sublistView(input, offset, end);
        out.addAll(engine.process(chunk));
      }
      return utf8.decode(out, allowMalformed: true);
    } catch (_) {
      return null;
    }
  }
}
