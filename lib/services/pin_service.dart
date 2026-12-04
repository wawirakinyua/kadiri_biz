import 'dart:convert';
import 'dart:math';
import 'package:cryptography/cryptography.dart';
import 'package:drift/drift.dart';
import '../data/database.dart';

enum PinStatus { ok, wrong, locked }

class PinResult {
  const PinResult(this.status, {this.attemptsLeft = 0, this.lockedUntil});
  final PinStatus status;
  final int attemptsLeft;
  final DateTime? lockedUntil;
}

/// FR1: PIN stored only as a salted, slow hash. Five wrong tries lock the app
/// for 5 minutes (proposed value).
class PinService {
  PinService(this.db);
  final AppDatabase db;

  static const maxAttempts = 5;
  static const lockDuration = Duration(minutes: 5);
  static final _kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 20000, // keeps unlock quick on low end phones
    bits: 256,
  );

  SimpleSelectStatement<$TraderProfilesTable, TraderProfile> get _me =>
      db.select(db.traderProfiles)..where((t) => t.id.equals('me'));

  Future<TraderProfile> _profile() async {
    final row = await _me.getSingleOrNull();
    if (row != null) return row;
    await db.into(db.traderProfiles).insert(
          TraderProfilesCompanion.insert(id: 'me', createdAt: DateTime.now()),
        );
    return _me.getSingle();
  }

  Future<String> _hash(String pin, List<int> salt) async {
    final key = await _kdf.deriveKeyFromPassword(password: pin, nonce: salt);
    return base64Encode(await key.extractBytes());
  }

  Future<bool> isPinSet() async => (await _profile()).pinHash != null;

  Future<void> setPin(String pin) async {
    if (!RegExp(r'^\d{4,6}$').hasMatch(pin)) {
      throw ArgumentError('PIN must be 4 to 6 digits');
    }
    final rng = Random.secure();
    final salt = List<int>.generate(16, (_) => rng.nextInt(256));
    final hash = await _hash(pin, salt);
    await _profile();
    await (db.update(db.traderProfiles)..where((t) => t.id.equals('me'))).write(
      TraderProfilesCompanion(
        pinHash: Value(hash),
        pinSalt: Value(base64Encode(salt)),
        failedAttempts: const Value(0),
        lockedUntil: const Value(null),
      ),
    );
  }

  Future<PinResult> verify(String pin) async {
    final p = await _profile();
    final now = DateTime.now();

    if (p.lockedUntil != null && p.lockedUntil!.isAfter(now)) {
      return PinResult(PinStatus.locked, lockedUntil: p.lockedUntil);
    }
    if (p.pinHash == null || p.pinSalt == null) {
      throw StateError('No PIN has been set');
    }

    final attempt = await _hash(pin, base64Decode(p.pinSalt!));
    final update = db.update(db.traderProfiles)..where((t) => t.id.equals('me'));

    if (attempt == p.pinHash) {
      await update.write(const TraderProfilesCompanion(
        failedAttempts: Value(0),
        lockedUntil: Value(null),
      ));
      return const PinResult(PinStatus.ok);
    }

    final failed = p.failedAttempts + 1;
    if (failed >= maxAttempts) {
      final until = now.add(lockDuration);
      await update.write(TraderProfilesCompanion(
        failedAttempts: const Value(0),
        lockedUntil: Value(until),
      ));
      return PinResult(PinStatus.locked, lockedUntil: until);
    }
    await update.write(TraderProfilesCompanion(failedAttempts: Value(failed)));
    return PinResult(PinStatus.wrong, attemptsLeft: maxAttempts - failed);
  }
}
