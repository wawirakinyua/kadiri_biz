import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../data/repository.dart';
import 'mpesa_parser.dart';
import 'sms_service.dart';

/// Finds M-PESA messages and files them as "waiting for you to confirm".
/// Nothing is ever recorded automatically, because anyone can fake a message.
class MpesaService {
  MpesaService(this.repo, this.sms);
  final Repository repo;
  final SmsService sms;

  static const FlutterSecureStorage _store = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const String _flag = 'mpesa_enabled';

  /// On only when the trader switched it on and Android still allows it.
  Future<bool> isEnabled() async {
    if ((await _store.read(key: _flag)) != '1') return false;
    return sms.hasPermission();
  }

  Future<bool> enable() async {
    final ok = await sms.hasPermission() || await sms.requestPermission();
    if (ok) await _store.write(key: _flag, value: '1');
    return ok;
  }

  Future<void> disable() => _store.write(key: _flag, value: '0');

  /// Reads messages from the last [days] days. Returns how many were new.
  Future<int> scan({int days = 7}) async {
    if (!await isEnabled()) return 0;
    final raw = await sms.readMpesa(since: DateTime.now().subtract(Duration(days: days)));
    final found = <MpesaTx>[];
    for (final m in raw) {
      final tx = MpesaParser.parse(m.body, m.date);
      if (tx != null) found.add(tx);
    }
    return repo.importMpesa(found);
  }

  static Future<void> clearLocalState() => _store.delete(key: _flag);
}
