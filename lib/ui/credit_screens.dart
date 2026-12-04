import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../app/strings.dart';
import '../app/theme.dart';
import '../data/database.dart';
import '../data/enums.dart';
import '../data/repository.dart';
import 'sheets.dart';
import 'widgets.dart';

class CreditScreen extends StatefulWidget {
  const CreditScreen({super.key});

  @override
  State<CreditScreen> createState() => _CreditScreenState();
}

class _CreditScreenState extends State<CreditScreen> {
  List<CustomerBalance> _rows = const [];
  int _total = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.read(context).services.repo;
    final rows = await repo.customerBalances();
    final total = rows.fold<int>(0, (s, r) => s + r.balanceCents);
    if (!mounted) return;
    setState(() {
      _rows = rows;
      _total = total;
    });
  }

  Future<void> _add() async {
    final c = await showAddCustomerSheet(context);
    if (c != null && mounted) _load();
  }

  Future<void> _openCustomer(Customer c) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => CustomerDetailScreen(customer: c)),
    );
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: context.tr('credit.title'),
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(color: AppColors.yellow, borderRadius: BorderRadius.circular(28)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('credit.totalOwed'), style: const TextStyle(fontSize: 14)),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(formatKes(_total), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 22),
                SectionTitle(context.tr('credit.customers')),
                if (_rows.isEmpty)
                  AppCard(child: Text(context.tr('credit.none'), style: const TextStyle(color: AppColors.muted)))
                else
                  for (final r in _rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        padding: const EdgeInsets.all(14),
                        onTap: () => _openCustomer(r.customer),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AppColors.yellow,
                              child: Text(initialOf(r.customer.name), style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(r.customer.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                  if (r.customer.phone != null)
                                    Text(r.customer.phone!, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                                ],
                              ),
                            ),
                            if (r.balanceCents > 0)
                              Text(formatKes(r.balanceCents), style: const TextStyle(color: AppColors.red, fontWeight: FontWeight.w800))
                            else
                              _Chip(text: context.tr('credit.settled'), bg: AppColors.greenSoft, fg: AppColors.green),
                          ],
                        ),
                      ),
                    ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: PrimaryButton(
              label: context.tr('sale.newCustomer'),
              icon: Icons.person_add_alt_1_rounded,
              onPressed: _add,
            ),
          ),
        ],
      ),
    );
  }
}

class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({super.key, required this.customer});
  final Customer customer;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  List<CreditEntryView> _entries = const [];
  int _balance = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.read(context).services.repo;
    final entries = await repo.creditEntryViews(widget.customer.id);
    final balance = entries.fold<int>(0, (s, e) => s + e.remainingCents);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _balance = balance;
    });
  }

  Future<void> _receive() async {
    final cents = await showDialog<int>(
      context: context,
      builder: (_) => _PaymentDialog(balance: _balance),
    );
    if (cents == null || !mounted) return;
    try {
      await context.repo.receivePayment(customerId: widget.customer.id, amountCents: cents);
      if (!mounted) return;
      showMsg(context, context.tr('credit.saved'));
      _load();
    } catch (_) {
      if (mounted) showMsg(context, context.tr('err.generic'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.customer;
    return ScreenScaffold(
      title: c.name,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(22),
            decoration: BoxDecoration(color: AppColors.yellow, borderRadius: BorderRadius.circular(28)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr('credit.balance'), style: const TextStyle(fontSize: 14)),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text(formatKes(_balance), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
                ),
                if (c.phone != null) ...[
                  const SizedBox(height: 6),
                  Text(c.phone!, style: const TextStyle(fontSize: 13)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 16),
          PrimaryButton(
            label: context.tr('credit.receive'),
            icon: Icons.payments_rounded,
            onPressed: _balance > 0 ? _receive : null,
          ),
          const SizedBox(height: 22),
          SectionTitle(context.tr('credit.entries')),
          if (_entries.isEmpty)
            AppCard(child: Text(context.tr('credit.noEntries'), style: const TextStyle(color: AppColors.muted)))
          else
            for (final e in _entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AppCard(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(e.itemName.isEmpty ? context.tr('btn.sale') : e.itemName, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                            Text(formatDate(e.entry.createdAt), style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                            const SizedBox(height: 6),
                            _statusChip(context, e.entry.status),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(formatKes(e.entry.amountCents), style: const TextStyle(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text(
                            '${context.tr('credit.remaining')}: ${formatKes(e.remainingCents)}',
                            style: const TextStyle(fontSize: 12, color: AppColors.muted),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }

  Widget _statusChip(BuildContext context, CreditStatus s) {
    final text = context.tr(statusKey(s));
    return switch (s) {
      CreditStatus.open => _Chip(text: text, bg: AppColors.redSoft, fg: AppColors.red),
      CreditStatus.partPaid => _Chip(text: text, bg: AppColors.yellowSoft, fg: AppColors.ink),
      CreditStatus.settled => _Chip(text: text, bg: AppColors.greenSoft, fg: AppColors.green),
    };
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.text, required this.bg, required this.fg});
  final String text;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(20)),
      child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
    );
  }
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.balance});
  final int balance;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  void _ok() {
    final v = parseCents(_ctrl.text);
    if (v == null || v <= 0) {
      setState(() => _error = context.tr('err.amount'));
      return;
    }
    if (v > widget.balance) {
      setState(() => _error = context.tr('credit.tooMuch'));
      return;
    }
    Navigator.of(context).pop(v);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: Colors.white,
      title: Text(context.tr('credit.receive')),
      content: TextField(
        controller: _ctrl,
        autofocus: true,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: amountFormatters,
        decoration: InputDecoration(
          labelText: context.tr('credit.payAmount'),
          errorText: _error,
          fillColor: const Color(0xFFF4F4F1),
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(context.tr('common.cancel'))),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(96, 46)),
          onPressed: _ok,
          child: Text(context.tr('common.save')),
        ),
      ],
    );
  }
}
