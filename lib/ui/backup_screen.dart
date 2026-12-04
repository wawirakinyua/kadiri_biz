import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../app/theme.dart';
import '../services/backup_crypto.dart';
import '../services/sync_service.dart';
import 'pin_gate_screen.dart';
import 'widgets.dart';

/// Backup, restore and the recovery code (FR9).
class BackupScreen extends StatefulWidget {
  const BackupScreen({super.key});

  @override
  State<BackupScreen> createState() => _BackupScreenState();
}

class _BackupScreenState extends State<BackupScreen> {
  BackupStatus? _status;
  bool _busy = false;
  String? _error;
  String? _info;
  final _code = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final sync = AppScope.read(context).services.sync;
    final s = await sync.status();
    if (!mounted) return;
    setState(() => _status = s);
  }

  String _message(Object e) {
    if (e is SyncException) {
      final text = context.tr('sync.err.${e.code}');
      final detail = e.detail;
      return (detail == null || detail.isEmpty) ? text : '$text\n($detail)';
    }
    return context.tr('err.generic');
  }

  Future<void> _guard(Future<void> Function() job) async {
    setState(() {
      _busy = true;
      _error = null;
      _info = null;
    });
    try {
      await job();
    } catch (e) {
      if (mounted) setState(() => _error = _message(e));
    }
    if (mounted) {
      setState(() => _busy = false);
      _load();
    }
  }

  Future<void> _upload() async {
    final sync = context.svc.sync;
    final n = await sync.syncNow();
    if (!mounted) return;
    setState(() => _info = n == 0 ? context.tr('backup.upToDate') : context.tr('backup.ok', {'n': '$n'}));
  }

  Future<void> _turnOn() => _guard(() async {
        final sync = context.svc.sync;
        final code = await sync.enableBackup();
        if (!mounted) return;
        await showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _CodeDialog(code: code, requireAck: true),
        );
        if (!mounted) return;
        await _upload();
      });

  Future<void> _showCode() async {
    final sync = context.svc.sync;
    final ok = await askPin(context);
    if (!ok || !mounted) return;
    final code = await sync.recoveryCode();
    if (code == null || !mounted) return;
    await showDialog<void>(
      context: context,
      builder: (_) => _CodeDialog(code: code, requireAck: false),
    );
  }

  Future<void> _restore() => _guard(() async {
        final app = AppScope.of(context);
        final n = await app.services.sync.restore(_code.text);
        if (!mounted) return;
        if (n == 0) {
          setState(() => _info = context.tr('backup.restoreNothing'));
          return;
        }
        final profile = await app.services.repo.profile();
        app.setLang(profile.language);
        _code.clear();
        if (!mounted) return;
        setState(() => _info = context.tr('backup.restored', {'n': '$n'}));
      });

  @override
  Widget build(BuildContext context) {
    final s = _status;
    return ScreenScaffold(
      title: context.tr('set.backup'),
      child: s == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
              children: [
                if (!s.configured)
                  AppCard(
                    color: AppColors.yellowSoft,
                    child: Text(context.tr('backup.notConfigured'), style: const TextStyle(height: 1.4)),
                  )
                else ...[
                  _statusCard(context, s),
                  const SizedBox(height: 16),
                  if (!s.enabled)
                    PrimaryButton(
                      label: context.tr('backup.turnOn'),
                      icon: Icons.cloud_upload_rounded,
                      busy: _busy,
                      onPressed: _turnOn,
                    )
                  else ...[
                    PrimaryButton(
                      label: context.tr('backup.now'),
                      icon: Icons.cloud_upload_rounded,
                      busy: _busy,
                      onPressed: () => _guard(_upload),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size.fromHeight(52),
                        backgroundColor: Colors.white,
                        foregroundColor: AppColors.ink,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                      ),
                      onPressed: _busy ? null : _showCode,
                      icon: const Icon(Icons.key_rounded),
                      label: Text(context.tr('backup.showCode')),
                    ),
                  ],
                  if (_error != null) ErrorText(_error),
                  if (_info != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(_info!, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.green, fontWeight: FontWeight.w700)),
                    ),
                  const SizedBox(height: 28),
                  SectionTitle(context.tr('backup.restoreTitle')),
                  TextField(
                    controller: _code,
                    textCapitalization: TextCapitalization.characters,
                    autocorrect: false,
                    decoration: InputDecoration(labelText: context.tr('backup.restoreHint')),
                  ),
                  const SizedBox(height: 12),
                  PrimaryButton(
                    label: context.tr('backup.restore'),
                    icon: Icons.cloud_download_rounded,
                    busy: _busy,
                    onPressed: _restore,
                  ),
                ],
              ],
            ),
    );
  }

  Widget _statusCard(BuildContext context, BackupStatus s) {
    final last = s.lastSync == null ? context.tr('backup.never') : context.tr('backup.last', {'time': formatDateTime(s.lastSync!)});
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(
                icon: s.enabled ? Icons.cloud_done_rounded : Icons.cloud_off_rounded,
                bg: s.enabled ? AppColors.greenSoft : AppColors.yellowSoft,
                fg: s.enabled ? AppColors.green : AppColors.ink,
                size: 48,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  s.enabled ? context.tr('backup.on') : context.tr('backup.off'),
                  style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(context.tr('backup.explain'), style: const TextStyle(color: AppColors.muted, height: 1.4)),
          if (s.enabled) ...[
            const SizedBox(height: 12),
            Text(last, style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(context.tr('set.pending', {'n': '${s.pending}'}), style: const TextStyle(color: AppColors.muted)),
          ],
        ],
      ),
    );
  }
}

class _CodeDialog extends StatefulWidget {
  const _CodeDialog({required this.code, required this.requireAck});
  final String code;
  final bool requireAck;

  @override
  State<_CodeDialog> createState() => _CodeDialogState();
}

class _CodeDialogState extends State<_CodeDialog> {
  bool _ack = false;

  @override
  Widget build(BuildContext context) {
    final groups = BackupCrypto.formatCode(widget.code).split(' ');
    final lines = groups.length >= 4 ? '${groups[0]} ${groups[1]}\n${groups[2]} ${groups[3]}' : groups.join(' ');
    return AlertDialog(
      backgroundColor: Colors.white,
      title: Text(context.tr('backup.codeTitle')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(context.tr('backup.codeWarn'), style: const TextStyle(height: 1.4)),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(color: AppColors.yellowSoft, borderRadius: BorderRadius.circular(16)),
              child: SelectableText(
                lines,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, letterSpacing: 2, fontFamily: 'monospace', height: 1.5),
              ),
            ),
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: BackupCrypto.formatCode(widget.code)));
                if (context.mounted) showMsg(context, context.tr('backup.copied'));
              },
              icon: const Icon(Icons.copy_rounded, size: 18),
              label: Text(context.tr('backup.copy')),
            ),
            if (widget.requireAck)
              CheckboxListTile(
                value: _ack,
                onChanged: (v) => setState(() => _ack = v ?? false),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                activeColor: AppColors.ink,
                title: Text(context.tr('backup.saved'), style: const TextStyle(fontSize: 14)),
              ),
          ],
        ),
      ),
      actions: [
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 46)),
          onPressed: (!widget.requireAck || _ack) ? () => Navigator.of(context).pop() : null,
          child: Text(context.tr('backup.done')),
        ),
      ],
    );
  }
}
