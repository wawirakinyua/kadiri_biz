import 'dart:math';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// The database key is random (NOT derived from the PIN) and lives in
/// Android Keystore-backed storage (Table 4.7).
class DbKey {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const _name = 'kadiri_db_key';

  /// Returns a 64-character hex string (256 bits), creating it on first launch.
  static Future<String> getOrCreate() async {
    final existing = await _storage.read(key: _name);
    if (existing != null && existing.length == 64) return existing;

    final rng = Random.secure();
    final bytes = List<int>.generate(32, (_) => rng.nextInt(256));
    final hex = bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    await _storage.write(key: _name, value: hex);
    return hex;
  }

  static Future<void> delete() => _storage.delete(key: _name);
}
