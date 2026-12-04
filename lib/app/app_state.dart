import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import '../data/database.dart';
import '../data/db_key.dart';
import '../data/repository.dart';
import '../services/mpesa_service.dart';
import '../services/pin_service.dart';
import '../services/sms_service.dart';
import '../services/sync_service.dart';
import 'strings.dart';

/// The database, repository and PIN service, created together.
class AppServices {
  AppServices._(this.db)
      : repo = Repository(db),
        pin = PinService(db),
        sms = SmsService() {
    mpesa = MpesaService(repo, sms);
    sync = SyncService(db, repo);
  }

  final AppDatabase db;
  final Repository repo;
  final PinService pin;
  final SmsService sms;
  late final MpesaService mpesa;
  late final SyncService sync;

  static Future<AppServices> open() async {
    final key = await DbKey.getOrCreate();
    return AppServices._(AppDatabase(key));
  }
}

/// Things the whole app shares: services, language and the locked state.
class AppState extends ChangeNotifier {
  AppState(this.services);

  AppServices services;
  String lang = 'en';
  bool unlocked = false;
  DateTime? pausedAt;
  final GlobalKey<NavigatorState> navigatorKey = GlobalKey<NavigatorState>();

  static const _secure = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
  );

  void setLang(String code) {
    if (code == lang) return;
    lang = code;
    notifyListeners();
  }

  /// NFR7: keep a record of when the trader agreed.
  Future<void> saveConsent() =>
      _secure.write(key: 'consent_at', value: DateTime.now().toIso8601String());

  /// FR10: erase the encrypted database, its key and the consent record,
  /// then open a fresh empty database.
  Future<void> wipeEverything() async {
    await deleteAllLocalData(services.db);
    await _secure.delete(key: 'consent_at');
    await SyncService.clearLocalState();
    await MpesaService.clearLocalState();
    services = await AppServices.open();
    lang = 'en';
    unlocked = false;
    notifyListeners();
  }
}

class AppScope extends InheritedNotifier<AppState> {
  const AppScope({super.key, required AppState state, required super.child})
      : super(notifier: state);

  /// Use inside build() and event handlers. The screen rebuilds when language changes.
  static AppState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppScope>()!.notifier!;

  /// Use inside initState(), where listening is not allowed.
  static AppState read(BuildContext context) =>
      context.getInheritedWidgetOfExactType<AppScope>()!.notifier!;
}

extension AppContext on BuildContext {
  AppState get app => AppScope.of(this);
  AppServices get svc => AppScope.of(this).services;
  Repository get repo => AppScope.of(this).services.repo;
  String tr(String key, [Map<String, String>? params]) =>
      Strings.of(AppScope.of(this).lang, key, params);
}
