import 'package:flutter_test/flutter_test.dart';
import 'package:kadiri_biz/services/backup_crypto.dart';

void main() {
  test('a recovery code has 20 safe symbols', () {
    final code = BackupCrypto.generateCode();
    expect(code.length, 20);
    expect(BackupCrypto.isValidCode(code), true);
    expect(BackupCrypto.formatCode(code).split(' ').length, 4);
  });

  test('typed codes are accepted with spaces and small letters', () {
    final code = BackupCrypto.generateCode();
    final typed = BackupCrypto.formatCode(code).toLowerCase();
    expect(BackupCrypto.normalizeCode(typed), code);
  });

  test('the same code always gives the same account and key', () async {
    final a = await BackupCrypto.deriveKeys('ABCDEFGHJKLMNPQRSTUV');
    final b = await BackupCrypto.deriveKeys('abcde fghjk lmnpq rstuv');
    final c = await BackupCrypto.deriveKeys('ABCDEFGHJKLMNPQRSTUW');
    expect(a.email, b.email);
    expect(a.password, b.password);
    expect(a.email, isNot(c.email));
  });

  test('records can be locked and opened, but not with the wrong code', () async {
    final keys = await BackupCrypto.deriveKeys('ABCDEFGHJKLMNPQRSTUV');
    final other = await BackupCrypto.deriveKeys('ABCDEFGHJKLMNPQRSTUW');
    final locked = await BackupCrypto.encrypt(keys.encryptionKey, '{"amount":1500}', 'sale_1');
    expect(locked.contains('1500'), false);
    expect(await BackupCrypto.decrypt(keys.encryptionKey, locked, 'sale_1'), '{"amount":1500}');
    expect(() => BackupCrypto.decrypt(other.encryptionKey, locked, 'sale_1'), throwsA(anything));
    expect(() => BackupCrypto.decrypt(keys.encryptionKey, locked, 'sale_2'), throwsA(anything));
  });
}
