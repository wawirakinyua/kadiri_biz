import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../services/pin_service.dart';
import 'home_screen.dart';
import 'widgets.dart';

class LockScreen extends StatefulWidget {
  const LockScreen({super.key});

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  DateTime? _lockedUntil;
  int? _triesLeft;
  Timer? _timer;
  String _name = '';

  @override
  void initState() {
    super.initState();
    _init();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _init() async {
    final repo = AppScope.read(context).services.repo;
    final p = await repo.profile();
    if (!mounted) return;
    setState(() => _name = p.ownerName.isNotEmpty ? p.ownerName : p.businessName);
    final until = p.lockedUntil;
    if (until != null && until.isAfter(DateTime.now())) _startLock(until);
  }

  void _startLock(DateTime until) {
    _timer?.cancel();
    setState(() {
      _lockedUntil = until;
      _triesLeft = null;
    });
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) {
        t.cancel();
        return;
      }
      if (!DateTime.now().isBefore(until)) {
        t.cancel();
        setState(() => _lockedUntil = null);
      } else {
        setState(() {});
      }
    });
  }

  Future<void> _onPin(String pin) async {
    final app = AppScope.of(context);
    final r = await app.services.pin.verify(pin);
    if (!mounted) return;
    switch (r.status) {
      case PinStatus.ok:
        app.unlocked = true;
        Navigator.of(context).pushAndRemoveUntil(fadeRoute(const HomeScreen()), (route) => false);
      case PinStatus.wrong:
        setState(() => _triesLeft = r.attemptsLeft);
      case PinStatus.locked:
        _startLock(r.lockedUntil ?? DateTime.now().add(PinService.lockDuration));
    }
  }

  @override
  Widget build(BuildContext context) {
    final locked = _lockedUntil != null;
    String? message;
    if (locked) {
      message = context.tr('lock.locked', {'time': formatRemaining(_lockedUntil!.difference(DateTime.now()))});
    } else if (_triesLeft != null) {
      message = context.tr('lock.wrong', {'n': '$_triesLeft'});
    }
    return PopScope(
      canPop: false,
      child: SoftBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const IconBubble(icon: Icons.lock_rounded, size: 64),
                    const SizedBox(height: 12),
                    const Text('KADIRI BIZ', style: TextStyle(fontSize: 14, letterSpacing: 3, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 28),
                    PinEntry(
                      title: context.tr('lock.title'),
                      subtitle: _name.isEmpty ? null : '${context.tr('home.hello')}, $_name',
                      message: message,
                      enabled: !locked,
                      onComplete: _onPin,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
