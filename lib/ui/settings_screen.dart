import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../app/theme.dart';
import '../services/pin_service.dart';
import 'backup_screen.dart';
import 'lock_screen.dart';
import 'mpesa_screen.dart';
import 'splash_screen.dart';
import 'widgets.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  String _business = '';
  String _owner = '';
  int _pending = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.read(context).services.repo;
    final p = await repo.profile();
    final pending = await repo.pendingSyncCount();
    if (!mounted) return;
    setState(() {
      _business = p.businessName;
      _owner = p.ownerName;
      _pending = pending;
    });
  }

  Future<void> _editProfile() async {
    final result = await showDialog<List<String>>(
      context: context,
      builder: (_) => _ProfileDialog(business: _business, owner: _owner),
    );
    if (result == null || !mounted) return;
    await context.repo.updateProfile(businessName: result[0], ownerName: result[1]);
    if (mounted) _load();
  }

  Future<void> _setLang(String code) async {
    final app = AppScope.of(context);
    app.setLang(code);
    await app.services.repo.updateProfile(language: code);
  }

  void _lockNow() {
    AppScope.of(context).unlocked = false;
    Navigator.of(context).pushAndRemoveUntil(fadeRoute(const LockScreen()), (route) => false);
  }

  Future<void> _openBackup() async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const BackupScreen()));
    if (mounted) _load();
  }

  Future<void> _backupInfo() async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(ctx.tr('set.backup')),
        content: Text('${ctx.tr('set.backupSoon')}\n\n${ctx.tr('set.pending', {'n': '$_pending'})}'),
        actions: [
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: const Size(96, 46)),
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _delete() async {
    final yes = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(ctx.tr('set.delete')),
        content: Text('${ctx.tr('set.deleteWarn')}\n\n${ctx.tr('set.deleteCloud')}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(ctx.tr('common.cancel'))),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.red,
              foregroundColor: Colors.white,
              minimumSize: const Size(96, 46),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(ctx.tr('set.deleteConfirm')),
          ),
        ],
      ),
    );
    if (yes != true || !mounted) return;
    final app = AppScope.of(context);
    final sync = app.services.sync;
    if (await sync.isEnabled()) {
      if (!mounted) return;
      final ask = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text(ctx.tr('set.deleteAsk')),
          actions: [
            TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(ctx.tr('set.deleteAskNo'))),
            FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(96, 46)),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(ctx.tr('set.deleteAskYes')),
            ),
          ],
        ),
      );
      if (!mounted) return;
      if (ask == true) {
        try {
          final profile = await app.services.repo.profile();
          await sync.requestCloudDeletion(
            phone: profile.phone ?? '',
            owner: profile.ownerName,
            business: profile.businessName,
          );
        } catch (_) {
          if (!mounted) return;
          final onlyPhone = await showDialog<bool>(
            context: context,
            builder: (ctx) => AlertDialog(
              backgroundColor: Colors.white,
              content: Text(ctx.tr('set.deleteReqFail')),
              actions: [
                TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: Text(ctx.tr('common.cancel'))),
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(96, 46)),
                  onPressed: () => Navigator.of(ctx).pop(true),
                  child: Text(ctx.tr('set.deleteOnlyPhone')),
                ),
              ],
            ),
          );
          if (onlyPhone != true || !mounted) return;
        }
      }
    }
    await app.wipeEverything();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(fadeRoute(const SplashScreen()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    final app = context.app;
    return ScreenScaffold(
      title: context.tr('set.title'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          AppCard(
            onTap: _editProfile,
            child: Row(
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: AppColors.yellow,
                  child: Text(initialOf(_business.isNotEmpty ? _business : _owner), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink)),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(_business.isEmpty ? context.tr('set.business') : _business, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                      if (_owner.isNotEmpty) Text(_owner, style: const TextStyle(color: AppColors.muted)),
                    ],
                  ),
                ),
                const Icon(Icons.edit_rounded, color: AppColors.muted),
              ],
            ),
          ),
          const SizedBox(height: 16),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IconBubble(icon: Icons.language_rounded, bg: Color(0xFFE9E9F7), fg: Color(0xFF5B5BD6), size: 42),
                    const SizedBox(width: 12),
                    Text(context.tr('set.language'), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    ChoiceChip(
                      label: const Text('English'),
                      selected: app.lang == 'en',
                      showCheckmark: false,
                      selectedColor: AppColors.yellow,
                      onSelected: (_) => _setLang('en'),
                    ),
                    const SizedBox(width: 10),
                    ChoiceChip(
                      label: const Text('Kiswahili'),
                      selected: app.lang == 'sw',
                      showCheckmark: false,
                      selectedColor: AppColors.yellow,
                      onSelected: (_) => _setLang('sw'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _tile(Icons.pin_rounded, AppColors.yellowSoft, AppColors.ink, context.tr('set.pin'), null, () {
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const ChangePinScreen()));
          }),
          const SizedBox(height: 12),
          _tile(Icons.lock_rounded, AppColors.greenSoft, AppColors.green, context.tr('set.lock'), null, _lockNow),
          const SizedBox(height: 12),
          _tile(Icons.sms_rounded, AppColors.yellowSoft, AppColors.ink, context.tr('mpesa.title'), null, () {
            Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const MpesaScreen()));
          }),
          const SizedBox(height: 12),
          _tile(Icons.cloud_upload_rounded, AppColors.greenSoft, AppColors.green, context.tr('set.backup'),
              context.tr('set.pending', {'n': '$_pending'}), _openBackup),
          const SizedBox(height: 12),
          _tile(Icons.delete_forever_rounded, AppColors.redSoft, AppColors.red, context.tr('set.delete'), null, _delete),
          const SizedBox(height: 28),
          const Center(child: Text('KADIRI BIZ 0.1', style: TextStyle(color: AppColors.muted, fontSize: 12))),
        ],
      ),
    );
  }

  Widget _tile(IconData icon, Color bg, Color fg, String title, String? subtitle, VoidCallback onTap) {
    return AppCard(
      onTap: onTap,
      child: Row(
        children: [
          IconBubble(icon: icon, bg: bg, fg: fg, size: 42),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
                if (subtitle != null) Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    );
  }
}

class _ProfileDialog extends StatefulWidget {
  const _ProfileDialog({required this.business, required this.owner});
  final String business;
  final String owner;

  @override
  State<_ProfileDialog> createState() => _ProfileDialogState();
}

class _ProfileDialogState extends State<_ProfileDialog> {
  late final TextEditingController _business = TextEditingController(text: widget.business);
  late final TextEditingController _owner = TextEditingController(text: widget.owner);

  @override
  void dispose() {
    _business.dispose();
    _owner.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      title: Text(context.tr('set.business')),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _business,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: context.tr('setup.business'), fillColor: const Color(0xFFF4F4F1)),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _owner,
            textCapitalization: TextCapitalization.words,
            decoration: InputDecoration(labelText: context.tr('setup.owner'), fillColor: const Color(0xFFF4F4F1)),
          ),
        ],
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.tr('common.cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 46)),
          onPressed: () => Navigator.of(context).pop([_business.text.trim(), _owner.text.trim()]),
          child: Text(context.tr('common.save')),
        ),
      ],
    );
  }
}

/// Check the old PIN, then set and confirm a new one.
class ChangePinScreen extends StatefulWidget {
  const ChangePinScreen({super.key});

  @override
  State<ChangePinScreen> createState() => _ChangePinScreenState();
}

class _ChangePinScreenState extends State<ChangePinScreen> {
  int _stage = 0; // 0 old, 1 new, 2 confirm
  String? _newPin;
  String? _message;

  Future<void> _onPin(String pin) async {
    final app = AppScope.of(context);
    if (_stage == 0) {
      final r = await app.services.pin.verify(pin);
      if (!mounted) return;
      switch (r.status) {
        case PinStatus.ok:
          setState(() {
            _message = null;
            _stage = 1;
          });
        case PinStatus.wrong:
          setState(() => _message = context.tr('lock.wrong', {'n': '${r.attemptsLeft}'}));
        case PinStatus.locked:
          final left = (r.lockedUntil ?? DateTime.now()).difference(DateTime.now());
          setState(() => _message = context.tr('lock.locked', {'time': formatRemaining(left)}));
      }
      return;
    }
    if (_stage == 1) {
      setState(() {
        _newPin = pin;
        _message = null;
        _stage = 2;
      });
      return;
    }
    if (pin != _newPin) {
      setState(() {
        _newPin = null;
        _message = context.tr('setup.pinMismatch');
        _stage = 1;
      });
      return;
    }
    await app.services.pin.setPin(pin);
    if (!mounted) return;
    showMsg(context, context.tr('pin.changed'));
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final key = switch (_stage) {
      0 => 'pin.old',
      1 => 'pin.new',
      _ => 'pin.confirmNew',
    };
    return ScreenScaffold(
      title: context.tr('set.pin'),
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: PinEntry(title: context.tr(key), message: _message, onComplete: _onPin),
        ),
      ),
    );
  }
}
