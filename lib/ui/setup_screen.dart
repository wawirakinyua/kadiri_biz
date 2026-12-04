import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/theme.dart';
import 'home_screen.dart';
import 'widgets.dart';

/// First launch only: language, names, consent, then create a PIN.
class SetupScreen extends StatefulWidget {
  const SetupScreen({super.key});

  @override
  State<SetupScreen> createState() => _SetupScreenState();
}

class _SetupScreenState extends State<SetupScreen> {
  int _stage = 0; // 0 details, 1 create PIN, 2 confirm PIN
  final _business = TextEditingController();
  final _owner = TextEditingController();
  bool _consent = false;
  String? _error;
  String? _firstPin;
  String? _pinMessage;

  @override
  void dispose() {
    _business.dispose();
    _owner.dispose();
    super.dispose();
  }

  void _continue() {
    if (!_consent) {
      setState(() => _error = context.tr('setup.needConsent'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _stage = 1;
    });
  }

  Future<void> _onPin(String pin) async {
    if (_stage == 1) {
      setState(() {
        _firstPin = pin;
        _pinMessage = null;
        _stage = 2;
      });
      return;
    }
    if (pin != _firstPin) {
      setState(() {
        _firstPin = null;
        _pinMessage = context.tr('setup.pinMismatch');
        _stage = 1;
      });
      return;
    }
    final app = AppScope.of(context);
    await app.services.pin.setPin(pin);
    await app.services.repo.updateProfile(
      businessName: _business.text.trim(),
      ownerName: _owner.text.trim(),
      language: app.lang,
    );
    await app.saveConsent();
    app.unlocked = true;
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(fadeRoute(const HomeScreen()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ScreenScaffold(
      title: context.tr('setup.welcome'),
      showBack: _stage > 0,
      onBack: () => setState(() {
        _pinMessage = null;
        _firstPin = null;
        _stage = 0;
      }),
      child: _stage == 0 ? _details(context, app) : _pinStage(context),
    );
  }

  Widget _pinStage(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: PinEntry(
          title: context.tr(_stage == 1 ? 'setup.createPin' : 'setup.confirmPin'),
          subtitle: _stage == 1 ? context.tr('setup.createPinSub') : null,
          message: _pinMessage,
          onComplete: _onPin,
        ),
      ),
    );
  }

  Widget _details(BuildContext context, AppState app) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        Text(context.tr('setup.language'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
        const SizedBox(height: 10),
        Row(
          children: [
            ChoiceChip(
              label: const Text('English'),
              selected: app.lang == 'en',
              showCheckmark: false,
              selectedColor: AppColors.yellow,
              onSelected: (_) => app.setLang('en'),
            ),
            const SizedBox(width: 10),
            ChoiceChip(
              label: const Text('Kiswahili'),
              selected: app.lang == 'sw',
              showCheckmark: false,
              selectedColor: AppColors.yellow,
              onSelected: (_) => app.setLang('sw'),
            ),
          ],
        ),
        const SizedBox(height: 22),
        TextField(
          controller: _business,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: context.tr('setup.business')),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _owner,
          textCapitalization: TextCapitalization.words,
          decoration: InputDecoration(labelText: context.tr('setup.owner')),
        ),
        const SizedBox(height: 12),
        CheckboxListTile(
          value: _consent,
          onChanged: (v) => setState(() => _consent = v ?? false),
          controlAffinity: ListTileControlAffinity.leading,
          contentPadding: EdgeInsets.zero,
          activeColor: AppColors.ink,
          title: Text(context.tr('setup.consent'), style: const TextStyle(fontSize: 14)),
        ),
        ErrorText(_error),
        const SizedBox(height: 20),
        PrimaryButton(label: context.tr('common.next'), onPressed: _continue),
      ],
    );
  }
}
