import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:sqlite3/open.dart';
import 'package:sqlite3/sqlite3.dart';

import 'db_key.dart';
import 'enums.dart';
import 'tables.dart';

part 'database.g.dart';

Future<File> _dbFile() async {
  final dir = await getApplicationDocumentsDirectory();
  return File(p.join(dir.path, 'kadiri.db'));
}

/// Opens the SQLite file encrypted with SQLCipher (256-bit AES).
QueryExecutor _open(String hexKey) {
  return LazyDatabase(() async {
    open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
    final file = await _dbFile();
    final tempDir = (await getTemporaryDirectory()).path;
    sqlite3.tempDirectory = tempDir;

    return NativeDatabase.createInBackground(
      file,
      isolateSetup: () async {
        open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
        sqlite3.tempDirectory = tempDir;
      },
      setup: (rawDb) {
        final result = rawDb.select('PRAGMA cipher_version;');
        if (result.isEmpty) {
          throw StateError('SQLCipher is not available: database would be unencrypted.');
        }
        rawDb.execute("PRAGMA key = \"x'$hexKey'\";");
      },
    );
  });
}

@DriftDatabase(tables: [
  TraderProfiles,
  Items,
  Customers,
  Sales,
  Expenses,
  CreditEntries,
  Payments,
  SyncQueue,
  MpesaMessages,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase(String hexKey) : super(_open(hexKey));

  @override
  int get schemaVersion => 2;

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onUpgrade: (m, from, to) async {
          // Version 2 added the M-PESA messages table. Existing records stay untouched.
          if (from < 2) {
            await m.createTable(mpesaMessages);
          }
        },
        beforeOpen: (details) async {
          await customStatement('PRAGMA foreign_keys = ON');
        },
      );
}

/// FR10 / BR7: erase the encrypted database file and its key.
Future<void> deleteAllLocalData(AppDatabase db) async {
  await db.close();
  final file = await _dbFile();
  if (await file.exists()) await file.delete();
  await DbKey.delete();
}
