import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;

import '../data/database.dart';
import '../data/firebase_config.dart';
import '../data/repository.dart';
import 'backup_crypto.dart';

/// A problem during backup or restore. [code] picks the message the trader sees.
class SyncException implements Exception {
  SyncException(this.code, [this.detail]);
  final String code;
  final String? detail;

  @override
  String toString() => 'SyncException($code${detail == null ? '' : ': $detail'})';
}

class BackupStatus {
  const BackupStatus({
    required this.configured,
    required this.enabled,
    required this.pending,
    this.lastSync,
  });
  final bool configured;
  final bool enabled;
  final int pending;
  final DateTime? lastSync;
}

/// Offline first backup (BR6). The phone stays the source of truth.
/// Every record is locked with the recovery code on the phone, then uploaded
/// from the sync queue. A queue row is removed only after the cloud confirms,
/// and record ids are unique, so sending twice never creates a duplicate.
class SyncService {
  SyncService(this.db, this.repo);
  final AppDatabase db;
  final Repository repo;

  static const FlutterSecureStorage _store = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );
  static const String _kEnabled = 'backup_enabled';
  static const String _kCode = 'backup_code';
  static const String _kUid = 'backup_uid';
  static const String _kRefresh = 'backup_refresh';
  static const String _kLast = 'backup_last';

  // Parents are restored before the records that point at them.
  static const List<String> _typeOrder = [
    'item',
    'customer',
    'sale',
    'expense',
    'credit_entry',
    'payment',
    'mpesa',
    'profile',
  ];

  String? _idToken;
  DateTime? _idExpiry;
  bool _running = false;

  String get _docsUrl =>
      'https://firestore.googleapis.com/v1/projects/$kFirebaseProjectId/databases/(default)/documents';
  String get _docsName => 'projects/$kFirebaseProjectId/databases/(default)/documents';

  void _requireConfigured() {
    if (!firebaseConfigured) throw SyncException('notConfigured');
  }

  // ---------------------------------------------------------------- status
  Future<bool> isEnabled() async =>
      firebaseConfigured && (await _store.read(key: _kEnabled)) == '1';

  Future<BackupStatus> status() async {
    final last = await _store.read(key: _kLast);
    final ms = last == null ? null : int.tryParse(last);
    return BackupStatus(
      configured: firebaseConfigured,
      enabled: await isEnabled(),
      pending: await repo.pendingSyncCount(),
      lastSync: ms == null ? null : DateTime.fromMillisecondsSinceEpoch(ms),
    );
  }

  Future<String?> recoveryCode() => _store.read(key: _kCode);

  static Future<void> clearLocalState() async {
    for (final k in [_kEnabled, _kCode, _kUid, _kRefresh, _kLast]) {
      await _store.delete(key: k);
    }
  }

  // ------------------------------------------------------------------ http
  Future<http.Response> _send(Future<http.Response> Function() call) async {
    try {
      return await call().timeout(const Duration(seconds: 30));
    } on TimeoutException {
      throw SyncException('offline');
    } on IOException {
      throw SyncException('offline');
    } on http.ClientException {
      throw SyncException('offline');
    }
  }

  Map<String, dynamic> _decode(http.Response r) {
    var body = <String, dynamic>{};
    try {
      final d = jsonDecode(utf8.decode(r.bodyBytes));
      if (d is Map<String, dynamic>) body = d;
    } catch (_) {}
    if (r.statusCode >= 200 && r.statusCode < 300) return body;
    throw _toException(r.statusCode, body);
  }

  SyncException _toException(int status, Map<String, dynamic> body) {
    final err = body['error'];
    final message = (err is Map ? (err['message'] ?? '') : '').toString();
    final upper = message.toUpperCase();
    if (upper.contains('EMAIL_EXISTS')) return SyncException('emailExists');
    if (upper.contains('EMAIL_NOT_FOUND') ||
        upper.contains('INVALID_PASSWORD') ||
        upper.contains('INVALID_LOGIN_CREDENTIALS')) {
      return SyncException('badCode');
    }
    if (upper.contains('OPERATION_NOT_ALLOWED') || upper.contains('ADMIN_ONLY_OPERATION')) {
      return SyncException('providerOff');
    }
    if (upper.contains('API KEY') || upper.contains('API_KEY')) return SyncException('badConfig', message);
    if (upper.contains('TOKEN_EXPIRED') ||
        upper.contains('INVALID_REFRESH_TOKEN') ||
        upper.contains('USER_NOT_FOUND') ||
        upper.contains('USER_DISABLED')) {
      return SyncException('auth', message);
    }
    if (status == 403) return SyncException('rules', message);
    if (status == 404) return SyncException('badConfig', message);
    return SyncException('server', '$status $message');
  }

  Map<String, String> _jsonHeaders([String? token]) => {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  // ------------------------------------------------------------------ auth
  Future<void> _authenticate(BackupKeys keys, {required bool create}) async {
    final endpoint = create ? 'signUp' : 'signInWithPassword';
    final url = 'https://identitytoolkit.googleapis.com/v1/accounts:$endpoint?key=$kFirebaseApiKey';
    final r = await _send(() => http.post(
          Uri.parse(url),
          headers: _jsonHeaders(),
          body: jsonEncode({'email': keys.email, 'password': keys.password, 'returnSecureToken': true}),
        ));
    final j = _decode(r);
    final token = j['idToken'];
    final refresh = j['refreshToken'];
    final uid = j['localId'];
    if (token is! String || refresh is! String || uid is! String) throw SyncException('auth');
    _idToken = token;
    _idExpiry = DateTime.now().add(Duration(seconds: int.tryParse('${j['expiresIn']}') ?? 3600));
    await _store.write(key: _kRefresh, value: refresh);
    await _store.write(key: _kUid, value: uid);
  }

  Future<String> _token() async {
    final now = DateTime.now();
    final cached = _idToken;
    final expiry = _idExpiry;
    if (cached != null && expiry != null && now.isBefore(expiry.subtract(const Duration(minutes: 2)))) {
      return cached;
    }
    final refresh = await _store.read(key: _kRefresh);
    if (refresh == null) throw SyncException('auth');
    final r = await _send(() => http.post(
          Uri.parse('https://securetoken.googleapis.com/v1/token?key=$kFirebaseApiKey'),
          body: {'grant_type': 'refresh_token', 'refresh_token': refresh},
        ));
    final j = _decode(r);
    final token = j['id_token'];
    if (token is! String) throw SyncException('auth');
    _idToken = token;
    _idExpiry = now.add(Duration(seconds: int.tryParse('${j['expires_in']}') ?? 3600));
    final newRefresh = j['refresh_token'];
    if (newRefresh is String) await _store.write(key: _kRefresh, value: newRefresh);
    final uid = j['user_id'];
    if (uid is String) await _store.write(key: _kUid, value: uid);
    return token;
  }

  Future<String> _uid() async {
    final uid = await _store.read(key: _kUid);
    if (uid == null) throw SyncException('auth');
    return uid;
  }

  // ---------------------------------------------------------------- set up
  /// Makes a new recovery code and cloud account. Returns the code, which the
  /// trader must write down. The first upload is done by [syncNow].
  Future<String> enableBackup() async {
    _requireConfigured();
    final code = BackupCrypto.generateCode();
    final keys = await BackupCrypto.deriveKeys(code);
    await _authenticate(keys, create: true);
    await _store.write(key: _kCode, value: code);
    await _store.write(key: _kEnabled, value: '1');
    await repo.updateProfile(); // queues the business details for upload
    return code;
  }

  // ---------------------------------------------------------------- upload
  Future<void> syncQuietly() async {
    try {
      if (await isEnabled()) await syncNow();
    } catch (_) {}
  }

  /// Uploads every waiting change. Returns how many records were sent.
  Future<int> syncNow() async {
    _requireConfigured();
    if (!await isEnabled()) throw SyncException('notEnabled');
    if (_running) return 0;
    _running = true;
    try {
      final code = await recoveryCode();
      if (code == null) throw SyncException('notEnabled');
      final keys = await BackupCrypto.deriveKeys(code);
      final token = await _token();
      final uid = await _uid();

      var sent = 0;
      while (true) {
        final rows = await (db.select(db.syncQueue)
              ..where((q) => q.status.equals('pending'))
              ..orderBy([(q) => OrderingTerm.asc(q.id)])
              ..limit(100))
            .get();
        if (rows.isEmpty) break;

        // Several changes to one record collapse into one upload of its latest state.
        final latest = <String, SyncItem>{};
        for (final r in rows) {
          latest['${r.recordType}|${r.recordId}'] = r;
        }

        final writes = <Map<String, dynamic>>[];
        for (final item in latest.values) {
          final json = await _read(item.recordType, item.recordId);
          if (json == null) continue;
          final docId = '${item.recordType}_${item.recordId}';
          final updated = json['updatedAt'];
          final ts = updated is int ? updated : DateTime.now().millisecondsSinceEpoch;
          writes.add({
            'update': {
              'name': '$_docsName/users/$uid/records/$docId',
              'fields': {
                'type': {'stringValue': item.recordType},
                'ts': {'integerValue': '$ts'},
                'blob': {'stringValue': await BackupCrypto.encrypt(keys.encryptionKey, jsonEncode(json), docId)},
              },
            },
          });
        }

        try {
          if (writes.isNotEmpty) {
            final r = await _send(() => http.post(
                  Uri.parse('$_docsUrl:commit'),
                  headers: _jsonHeaders(token),
                  body: jsonEncode({'writes': writes}),
                ));
            _decode(r);
          }
        } on SyncException {
          // Not acknowledged: keep every row and count the attempt (BR6).
          for (final r in rows) {
            await (db.update(db.syncQueue)..where((q) => q.id.equals(r.id)))
                .write(SyncQueueCompanion(attempts: Value(r.attempts + 1)));
          }
          rethrow;
        }

        // Acknowledged: now it is safe to remove these rows from the queue.
        await (db.delete(db.syncQueue)..where((q) => q.id.isIn(rows.map((r) => r.id).toList()))).go();
        sent += writes.length;
      }
      await _store.write(key: _kLast, value: '${DateTime.now().millisecondsSinceEpoch}');
      return sent;
    } finally {
      _running = false;
    }
  }

  /// The current state of a record as plain data, or null if it is gone.
  Future<Map<String, dynamic>?> _read(String type, String id) async {
    switch (type) {
      case 'item':
        return (await (db.select(db.items)..where((t) => t.id.equals(id))).getSingleOrNull())?.toJson();
      case 'customer':
        return (await (db.select(db.customers)..where((t) => t.id.equals(id))).getSingleOrNull())?.toJson();
      case 'sale':
        return (await (db.select(db.sales)..where((t) => t.id.equals(id))).getSingleOrNull())?.toJson();
      case 'expense':
        return (await (db.select(db.expenses)..where((t) => t.id.equals(id))).getSingleOrNull())?.toJson();
      case 'credit_entry':
        return (await (db.select(db.creditEntries)..where((t) => t.id.equals(id))).getSingleOrNull())
            ?.toJson();
      case 'payment':
        return (await (db.select(db.payments)..where((t) => t.id.equals(id))).getSingleOrNull())?.toJson();
      case 'mpesa':
        return (await (db.select(db.mpesaMessages)..where((t) => t.id.equals(id))).getSingleOrNull())
            ?.toJson();
      case 'profile':
        {
          // The PIN is never uploaded. A restored phone gets a new PIN.
          final p = await repo.profile();
          return {
            'businessName': p.businessName,
            'ownerName': p.ownerName,
            'phone': p.phone,
            'language': p.language,
          };
        }
    }
    return null;
  }

  // --------------------------------------------------------------- restore
  /// Downloads and opens every backed up record with the recovery [code].
  /// Records already on the phone are kept if they are newer. Returns the
  /// number of records found in the backup.
  Future<int> restore(String code) async {
    _requireConfigured();
    if (!BackupCrypto.isValidCode(code)) throw SyncException('badCode');
    final clean = BackupCrypto.normalizeCode(code);
    final keys = await BackupCrypto.deriveKeys(clean);
    await _authenticate(keys, create: false);
    final token = await _token();
    final uid = await _uid();

    final found = <Map<String, dynamic>>[];
    String? pageToken;
    do {
      final suffix = pageToken == null ? '' : '&pageToken=${Uri.encodeQueryComponent(pageToken)}';
      final r = await _send(() => http.get(
            Uri.parse('$_docsUrl/users/$uid/records?pageSize=200$suffix'),
            headers: _jsonHeaders(token),
          ));
      final body = _decode(r);
      final docs = body['documents'];
      if (docs is List) {
        for (final d in docs) {
          if (d is! Map) continue;
          final fields = d['fields'];
          if (fields is! Map) continue;
          final typeField = fields['type'];
          final blobField = fields['blob'];
          final type = typeField is Map ? typeField['stringValue'] : null;
          final blob = blobField is Map ? blobField['stringValue'] : null;
          final name = d['name'];
          if (type is! String || blob is! String || name is! String) continue;
          final docId = name.split('/').last;
          try {
            final clear = await BackupCrypto.decrypt(keys.encryptionKey, blob, docId);
            final json = jsonDecode(clear);
            if (json is Map<String, dynamic>) found.add({'type': type, 'json': json});
          } catch (_) {
            throw SyncException('corrupt');
          }
        }
      }
      final next = body['nextPageToken'];
      pageToken = next is String && next.isNotEmpty ? next : null;
    } while (pageToken != null);

    found.sort((a, b) => _typeOrder.indexOf(a['type'] as String).compareTo(_typeOrder.indexOf(b['type'] as String)));
    await db.transaction(() async {
      for (final f in found) {
        await _apply(f['type'] as String, f['json'] as Map<String, dynamic>);
      }
    });

    await _store.write(key: _kCode, value: clean);
    await _store.write(key: _kEnabled, value: '1');
    await _store.write(key: _kLast, value: '${DateTime.now().millisecondsSinceEpoch}');
    return found.length;
  }

  Future<void> _apply(String type, Map<String, dynamic> j) async {
    switch (type) {
      case 'item':
        {
          final row = Item.fromJson(j);
          final cur = await (db.select(db.items)..where((t) => t.id.equals(row.id))).getSingleOrNull();
          if (cur == null || cur.updatedAt.isBefore(row.updatedAt)) {
            await db.into(db.items).insertOnConflictUpdate(row);
          }
        }
      case 'customer':
        {
          final row = Customer.fromJson(j);
          final cur = await (db.select(db.customers)..where((t) => t.id.equals(row.id))).getSingleOrNull();
          if (cur == null || cur.updatedAt.isBefore(row.updatedAt)) {
            await db.into(db.customers).insertOnConflictUpdate(row);
          }
        }
      case 'sale':
        {
          final row = Sale.fromJson(j);
          final cur = await (db.select(db.sales)..where((t) => t.id.equals(row.id))).getSingleOrNull();
          if (cur == null || cur.updatedAt.isBefore(row.updatedAt)) {
            await db.into(db.sales).insertOnConflictUpdate(row);
          }
        }
      case 'expense':
        {
          final row = Expense.fromJson(j);
          final cur = await (db.select(db.expenses)..where((t) => t.id.equals(row.id))).getSingleOrNull();
          if (cur == null || cur.updatedAt.isBefore(row.updatedAt)) {
            await db.into(db.expenses).insertOnConflictUpdate(row);
          }
        }
      case 'credit_entry':
        {
          final row = CreditEntry.fromJson(j);
          final cur =
              await (db.select(db.creditEntries)..where((t) => t.id.equals(row.id))).getSingleOrNull();
          if (cur == null || cur.updatedAt.isBefore(row.updatedAt)) {
            await db.into(db.creditEntries).insertOnConflictUpdate(row);
          }
        }
      case 'payment':
        {
          final row = Payment.fromJson(j);
          final cur = await (db.select(db.payments)..where((t) => t.id.equals(row.id))).getSingleOrNull();
          if (cur == null || cur.updatedAt.isBefore(row.updatedAt)) {
            await db.into(db.payments).insertOnConflictUpdate(row);
          }
        }
      case 'mpesa':
        {
          final row = MpesaMessage.fromJson(j);
          final sameCode =
              await (db.select(db.mpesaMessages)..where((t) => t.code.equals(row.code))).getSingleOrNull();
          // The same message found on this phone first keeps its own record.
          if (sameCode == null || sameCode.id == row.id) {
            if (sameCode == null || sameCode.updatedAt.isBefore(row.updatedAt)) {
              await db.into(db.mpesaMessages).insertOnConflictUpdate(row);
            }
          }
        }
      case 'profile':
        {
          await repo.updateProfile(
            businessName: j['businessName'] as String?,
            ownerName: j['ownerName'] as String?,
            language: j['language'] as String?,
          );
          final phone = j['phone'];
          if (phone is String) {
            await (db.update(db.traderProfiles)..where((t) => t.id.equals('me')))
                .write(TraderProfilesCompanion(phone: Value(phone)));
          }
        }
    }
  }

  // -------------------------------------------------------------- deletion
  /// FR10: asks the administrator to delete the cloud copy. The administrator
  /// confirms the trader's identity by phone before deleting anything.
  Future<void> requestCloudDeletion({
    required String phone,
    required String owner,
    required String business,
  }) async {
    _requireConfigured();
    final token = await _token();
    final uid = await _uid();
    final fields = {
      'status': {'stringValue': 'pending'},
      'requestedAt': {'integerValue': '${DateTime.now().millisecondsSinceEpoch}'},
      'phone': {'stringValue': phone},
      'owner': {'stringValue': owner},
      'business': {'stringValue': business},
    };
    final r = await _send(() => http.patch(
          Uri.parse('$_docsUrl/deletion_requests/$uid'),
          headers: _jsonHeaders(token),
          body: jsonEncode({'fields': fields}),
        ));
    _decode(r);
  }
}
