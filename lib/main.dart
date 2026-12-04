import 'package:flutter/material.dart';
import 'package:sqlcipher_flutter_libs/sqlcipher_flutter_libs.dart';
import 'package:sqlite3/open.dart';

import 'app/app_state.dart';
import 'app/theme.dart';
import 'ui/lock_screen.dart';
import 'ui/splash_screen.dart';
import 'ui/widgets.dart';

/// The app locks itself again after being away this long.
const Duration kRelockAfter = Duration(seconds: 60);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  open.overrideFor(OperatingSystem.android, openCipherOnAndroid);
  final services = await AppServices.open();
  runApp(KadiriApp(state: AppState(services)));
}

class KadiriApp extends StatefulWidget {
  const KadiriApp({super.key, required this.state});
  final AppState state;

  @override
  State<KadiriApp> createState() => _KadiriAppState();
}

class _KadiriAppState extends State<KadiriApp> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    final state = widget.state;
    if (lifecycle == AppLifecycleState.paused) {
      state.pausedAt = DateTime.now();
    } else if (lifecycle == AppLifecycleState.resumed) {
      final at = state.pausedAt;
      state.pausedAt = null;
      if (at != null && state.unlocked && DateTime.now().difference(at) > kRelockAfter) {
        state.unlocked = false;
        state.navigatorKey.currentState?.pushAndRemoveUntil(
          fadeRoute(const LockScreen()),
          (route) => false,
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      state: widget.state,
      child: MaterialApp(
        title: 'KADIRI BIZ',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(),
        navigatorKey: widget.state.navigatorKey,
        home: const SplashScreen(),
      ),
    );
  }
}
