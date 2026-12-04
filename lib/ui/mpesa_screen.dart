import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../app/strings.dart';
import '../app/theme.dart';
import '../data/database.dart';
import '../data/enums.dart';
import '../data/repository.dart';
import '../services/mpesa_parser.dart';
import 'sheets.dart';
import 'widgets.dart';

/// M-PESA messages found on the phone. The trader confirms each one.
class MpesaScreen extends StatefulWidget {
  const MpesaScreen({super.key});

  @override
  State<MpesaScreen> createState() => _MpesaScreenState();
}

class _MpesaScreenState extends State<MpesaScreen> {
  bool? _enabled;
  bool _checking = false;
  late final Stream<List<MpesaMessage>> _pending;

  @override
  void initState() {
    super.initState();
    _pending = AppScope.read(context).services.repo.watchPendingMpesa();
    _init();
  }

  Future<void> _init() async {
    final svc = AppScope.read(context).services;
    final on = await svc.mpesa.isEnabled();
    if (!mounted) return;
    setState(() => _enabled = on);
    if (on) _check();
  }

  Future<void> _check() async {
    final svc = AppScope.read(context).services;
    setState(() => _checking = true);
    try {
      await svc.mpesa.scan();
    } catch (_) {}
    if (mounted) setState(() => _checking = false);
  }

  Future<void> _turnOn() async {
    final ok = await context.svc.mpesa.enable();
    if (!mounted) return;
    if (!ok) {
      showMsg(context, context.tr('mpesa.denied'));
      return;
    }
    setState(() => _enabled = true);
    _check();
  }

  Future<void> _turnOff() async {
    await context.svc.mpesa.disable();
    if (mounted) setState(() => _enabled = false);
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
      if (mounted) showMsg(context, context.tr('mpesa.done'));
    } catch (_) {
      if (mounted) showMsg(context, context.tr('err.generic'));
    }
  }

  Future<void> _asSale(MpesaMessage m) async {
    final item = await showModalBottomSheet<Item>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _ItemPicker(),
    );
    if (item == null || !mounted) return;
    final repo = context.repo;
    await _run(() => repo.mpesaToSale(m, item.id));
  }

  Future<void> _asCustomerPayment(MpesaMessage m) async {
    final customer = await showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => _CustomerPicker(message: m),
    );
    if (customer == null || !mounted) return;
    final repo = context.repo;
    await _run(() => repo.mpesaToCustomerPayment(m, customer.id));
  }

  Future<void> _asExpense(MpesaMessage m) async {
    final category = await showModalBottomSheet<ExpenseCategory>(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(ctx.tr('mpesa.pickCategory')),
              for (final c in ExpenseCategory.values)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(ctx.tr(categoryKey(c)), style: const TextStyle(fontWeight: FontWeight.w700)),
                  onTap: () => Navigator.of(ctx).pop(c),
                ),
            ],
          ),
        ),
      ),
    );
    if (category == null || !mounted) return;
    final repo = context.repo;
    await _run(() => repo.mpesaToExpense(m, category));
  }

  Future<void> _ignore(MpesaMessage m) async {
    final repo = context.repo;
    await repo.setMpesaStatus(m.id, MpesaStatus.ignored);
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    if (_enabled == null) {
      body = const Center(child: CircularProgressIndicator());
    } else if (_enabled == true) {
      body = _list(context);
    } else {
      body = _intro(context);
    }
    return ScreenScaffold(title: context.tr('mpesa.title'), child: body);
  }

  Widget _intro(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const IconBubble(icon: Icons.sms_rounded, size: 56),
              const SizedBox(height: 14),
              Text(context.tr('mpesa.intro'), style: const TextStyle(fontSize: 15, height: 1.4)),
            ],
          ),
        ),
        const SizedBox(height: 20),
        PrimaryButton(label: context.tr('mpesa.turnOn'), icon: Icons.check_rounded, onPressed: _turnOn),
      ],
    );
  }

  Widget _list(BuildContext context) {
    return StreamBuilder<List<MpesaMessage>>(
      stream: _pending,
      builder: (context, snap) {
        final items = snap.data ?? const <MpesaMessage>[];
        return ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
          children: [
            OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: Colors.white,
                foregroundColor: AppColors.ink,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onPressed: _checking ? null : _check,
              icon: _checking
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(Icons.refresh_rounded),
              label: Text(context.tr('mpesa.checkNow')),
            ),
            const SizedBox(height: 8),
            Text(context.tr('mpesa.safe'), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
            const SizedBox(height: 16),
            if (items.isEmpty)
              AppCard(child: Text(context.tr('mpesa.none'), style: const TextStyle(color: AppColors.muted)))
            else
              for (final m in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: _MpesaCard(
                    message: m,
                    onSale: () => _asSale(m),
                    onPayment: () => _asCustomerPayment(m),
                    onExpense: () => _asExpense(m),
                    onIgnore: () => _ignore(m),
                  ),
                ),
            const SizedBox(height: 8),
            if (items.isNotEmpty)
              TextButton(
                onPressed: () => context.repo.ignoreAllPendingMpesa(),
                child: Text(context.tr('mpesa.ignoreAll')),
              ),
            TextButton(onPressed: _turnOff, child: Text(context.tr('mpesa.turnOff'))),
          ],
        );
      },
    );
  }
}

class _MpesaCard extends StatelessWidget {
  const _MpesaCard({
    required this.message,
    required this.onSale,
    required this.onPayment,
    required this.onExpense,
    required this.onIgnore,
  });
  final MpesaMessage message;
  final VoidCallback onSale;
  final VoidCallback onPayment;
  final VoidCallback onExpense;
  final VoidCallback onIgnore;

  @override
  Widget build(BuildContext context) {
    final incoming = message.kind == MpesaKind.received;
    final kindKey = switch (message.kind) {
      MpesaKind.received => 'mpesa.received',
      MpesaKind.sent => 'mpesa.sent',
      MpesaKind.paid => 'mpesa.paid',
      MpesaKind.airtime => 'mpesa.airtime',
    };
    final name = (message.counterparty == null || message.counterparty!.isEmpty)
        ? 'M-PESA'
        : message.counterparty!;
    final filledSmall = FilledButton.styleFrom(minimumSize: const Size(0, 44));
    final outlinedSmall = OutlinedButton.styleFrom(minimumSize: const Size(0, 44));
    final textSmall = TextButton.styleFrom(minimumSize: const Size(0, 44));
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconBubble(
                icon: incoming ? Icons.south_west_rounded : Icons.north_east_rounded,
                bg: incoming ? AppColors.greenSoft : AppColors.redSoft,
                fg: incoming ? AppColors.green : AppColors.red,
                size: 46,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                    Text(
                      '${context.tr(kindKey)}, ${formatDateTime(message.occurredAt)}',
                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                    Text(
                      '${context.tr('mpesa.code')}: ${message.code}',
                      style: const TextStyle(fontSize: 12, color: AppColors.muted),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                '${incoming ? '+' : '-'}${formatKes(message.amountCents)}',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: incoming ? AppColors.green : AppColors.red),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              if (incoming) ...[
                FilledButton(style: filledSmall, onPressed: onSale, child: Text(context.tr('mpesa.recordSale'))),
                OutlinedButton(style: outlinedSmall, onPressed: onPayment, child: Text(context.tr('mpesa.customerPay'))),
              ] else
                FilledButton(style: filledSmall, onPressed: onExpense, child: Text(context.tr('mpesa.recordExpense'))),
              TextButton(style: textSmall, onPressed: onIgnore, child: Text(context.tr('mpesa.ignore'))),
            ],
          ),
        ],
      ),
    );
  }
}

class _ItemPicker extends StatelessWidget {
  const _ItemPicker();

  @override
  Widget build(BuildContext context) {
    final stream = AppScope.read(context).services.repo.watchItems();
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(context.tr('mpesa.pickItem')),
              Flexible(
                child: StreamBuilder<List<Item>>(
                  stream: stream,
                  builder: (context, snap) {
                    final items = snap.data ?? const <Item>[];
                    return ListView(
                      shrinkWrap: true,
                      children: [
                        for (final i in items)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: IconBubble(icon: iconFor(i.icon), size: 40),
                            title: Text(i.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                            onTap: () => Navigator.of(context).pop(i),
                          ),
                      ],
                    );
                  },
                ),
              ),
              const SizedBox(height: 8),
              PrimaryButton(
                label: context.tr('sale.addItem'),
                icon: Icons.add_rounded,
                onPressed: () async {
                  final item = await showAddItemSheet(context);
                  if (item != null && context.mounted) Navigator.of(context).pop(item);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CustomerPicker extends StatefulWidget {
  const _CustomerPicker({required this.message});
  final MpesaMessage message;

  @override
  State<_CustomerPicker> createState() => _CustomerPickerState();
}

class _CustomerPickerState extends State<_CustomerPicker> {
  List<CustomerBalance>? _rows;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.read(context).services.repo;
    final all = await repo.customerBalances();
    final key = MpesaParser.phoneKey(widget.message.phone);
    final owing = all.where((r) => r.balanceCents > 0).toList();
    // A customer whose phone matches the payer goes to the top.
    owing.sort((a, b) {
      final am = key != null && MpesaParser.phoneKey(a.customer.phone) == key ? 0 : 1;
      final bm = key != null && MpesaParser.phoneKey(b.customer.phone) == key ? 0 : 1;
      return am.compareTo(bm);
    });
    if (!mounted) return;
    setState(() => _rows = owing);
  }

  @override
  Widget build(BuildContext context) {
    final rows = _rows;
    final key = MpesaParser.phoneKey(widget.message.phone);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.7),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionTitle(context.tr('mpesa.pickCustomer')),
              if (rows == null)
                const Center(child: CircularProgressIndicator())
              else if (rows.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(context.tr('mpesa.noCustomers'), style: const TextStyle(color: AppColors.muted)),
                )
              else
                Flexible(
                  child: ListView(
                    shrinkWrap: true,
                    children: [
                      for (final r in rows)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: CircleAvatar(
                            backgroundColor: AppColors.yellow,
                            child: Text(initialOf(r.customer.name), style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
                          ),
                          title: Text(r.customer.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            '${context.tr('credit.balance')}: ${formatKes(r.balanceCents)}',
                            style: TextStyle(
                              color: key != null && MpesaParser.phoneKey(r.customer.phone) == key ? AppColors.green : AppColors.muted,
                            ),
                          ),
                          onTap: () {
                            if (widget.message.amountCents > r.balanceCents) {
                              setState(() => _error = context.tr('credit.tooMuch'));
                              return;
                            }
                            Navigator.of(context).pop(r.customer);
                          },
                        ),
                    ],
                  ),
                ),
              ErrorText(_error),
            ],
          ),
        ),
      ),
    );
  }
}
