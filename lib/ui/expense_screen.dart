import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../data/enums.dart';
import 'widgets.dart';

class ExpenseScreen extends StatefulWidget {
  const ExpenseScreen({super.key});

  @override
  State<ExpenseScreen> createState() => _ExpenseScreenState();
}

class _ExpenseScreenState extends State<ExpenseScreen> {
  ExpenseCategory _category = ExpenseCategory.stockPurchase;
  final _amount = TextEditingController();
  final _note = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final cents = parseCents(_amount.text);
    if (cents == null || cents <= 0) {
      setState(() => _error = context.tr('err.amount'));
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.repo.recordExpense(category: _category, amountCents: cents, note: _note.text);
      if (!mounted) return;
      showMsg(context, context.tr('exp.saved'));
      Navigator.of(context).pop();
    } catch (_) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = context.tr('err.generic');
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return ScreenScaffold(
      title: context.tr('exp.title'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          SectionTitle(context.tr('exp.what')),
          OptionCard(
            icon: Icons.inventory_2_rounded,
            label: context.tr('cat.stock'),
            subtitle: context.tr('cat.stockHint'),
            selected: _category == ExpenseCategory.stockPurchase,
            showChevron: false,
            onTap: () => setState(() => _category = ExpenseCategory.stockPurchase),
          ),
          const SizedBox(height: 12),
          OptionCard(
            icon: Icons.receipt_long_rounded,
            label: context.tr('cat.operating'),
            subtitle: context.tr('cat.operatingHint'),
            selected: _category == ExpenseCategory.operating,
            showChevron: false,
            onTap: () => setState(() => _category = ExpenseCategory.operating),
          ),
          const SizedBox(height: 12),
          OptionCard(
            icon: Icons.home_rounded,
            label: context.tr('cat.personal'),
            subtitle: context.tr('cat.personalHint'),
            selected: _category == ExpenseCategory.personalWithdrawal,
            showChevron: false,
            onTap: () => setState(() => _category = ExpenseCategory.personalWithdrawal),
          ),
          const SizedBox(height: 22),
          TextField(
            controller: _amount,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: amountFormatters,
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
            decoration: InputDecoration(labelText: context.tr('exp.amount')),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(labelText: context.tr('exp.note')),
          ),
          ErrorText(_error),
          const SizedBox(height: 20),
          PrimaryButton(label: context.tr('common.save'), icon: Icons.check_rounded, busy: _busy, onPressed: _save),
        ],
      ),
    );
  }
}
