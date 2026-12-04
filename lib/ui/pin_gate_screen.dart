import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../services/pin_service.dart';
import 'widgets.dart';

/// Asks for the PIN again before something sensitive, such as showing the
/// recovery code. Returns true only when the PIN was correct.
Future<bool> askPin(BuildContext context) async {
  final ok = await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(builder: (_) => const PinGateScreen()),
  );
  return ok == true;
}

class PinGateScreen extends StatefulWidget {
  const PinGateScreen({super.key});

  @override
  State<PinGateScreen> createState() => _PinGateScreenState();
}

class _PinGateScreenState extends State<PinGateScreen> {
  String? _message;

  Future<void> _onPin(String pin) async {
    final r = await AppScope.of(context).services.pin.verify(pin);
    if (!mounted) return;
    switch (r.status) {
      case PinStatus.ok:
        Navigator.of(context).pop(true);
      case PinStatus.wrong:
        setState(() => _message = context.tr('lock.wrong', {'n': '${r.attemptsLeft}'}));
      case PinStatus.locked:
        final left = (r.lockedUntil ?? DateTime.now()).difference(DateTime.now());
        setState(() => _message = context.tr('lock.locked', {'time': formatRemaining(left)}));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: context.tr('pin.confirm'),
      onBack: () => Navigator.of(context).pop(false),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: PinEntry(title: context.tr('pin.confirm'), message: _message, onComplete: _onPin),
        ),
      ),
    );
  }
}
