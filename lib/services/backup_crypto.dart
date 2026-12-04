import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

class BackupKeys {
  const BackupKeys({required this.encryptionKey, required this.email, required this.password});

  /// Locks every record on the phone before it is uploaded.
  final SecretKey encryptionKey;

  /// Sign in details for the cloud account. Both are made from the recovery
  /// code, so the same code on a new phone reaches the same backup.
  final String email;
  final String password;
}

/// The recovery code is the only secret. The cloud holds locked data only.
class BackupCrypto {
  // 32 symbols without confusing pairs (no 0 O 1 I), so 20 symbols is 100 bits.
  static const String _alphabet = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
  static const int codeLength = 20;
  static final AesGcm _aes = AesGcm.with256bits();

  static String generateCode() {
    final rng = Random.secure();
    return List.generate(codeLength, (_) => _alphabet[rng.nextInt(_alphabet.length)]).join();
  }

  /// Accepts spaces, small letters and dashes when the trader types the code.
  static String normalizeCode(String code) => code.toUpperCase().replaceAll(RegExp(r'[^A-Z0-9]'), '');

  static bool isValidCode(String code) {
    final c = normalizeCode(code);
    return c.length == codeLength && c.split('').every((ch) => _alphabet.contains(ch));
  }

  /// "ABCDE FGHJK LMNPQ RSTUV" for easy copying on paper.
  static String formatCode(String code) {
    final c = normalizeCode(code);
    return [for (var i = 0; i < c.length; i += 5) c.substring(i, i + 5 > c.length ? c.length : i + 5)].join(' ');
  }

  static String _hex(List<int> bytes) => bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static Future<BackupKeys> deriveKeys(String code) async {
    final hkdf = Hkdf(hmac: Hmac.sha256(), outputLength: 32);
    final master = SecretKey(utf8.encode(normalizeCode(code)));
    final salt = utf8.encode('kadiri biz backup version one');

    Future<List<int>> part(String label) async {
      final key = await hkdf.deriveKey(secretKey: master, nonce: salt, info: utf8.encode(label));
      return key.extractBytes();
    }

    final enc = await part('encryption');
    final account = await part('account');
    final pass = await part('password');
    return BackupKeys(
      encryptionKey: SecretKey(enc),
      email: 'u${_hex(account.sublist(0, 16))}@kadiribiz.app',
      password: base64Url.encode(pass).replaceAll('=', ''),
    );
  }

  /// The document id is mixed in, so a record cannot be swapped for another.
  static Future<String> encrypt(SecretKey key, String plain, String docId) async {
    final box = await _aes.encrypt(utf8.encode(plain), secretKey: key, aad: utf8.encode(docId));
    return base64.encode(box.concatenation());
  }

  static Future<String> decrypt(SecretKey key, String encoded, String docId) async {
    final box = SecretBox.fromConcatenation(base64.decode(encoded), nonceLength: 12, macLength: 16);
    final clear = await _aes.decrypt(box, secretKey: key, aad: utf8.encode(docId));
    return utf8.decode(clear);
  }
}
