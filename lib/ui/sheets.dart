import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../app/theme.dart';
import '../data/database.dart';
import 'widgets.dart';

Future<Item?> showAddItemSheet(BuildContext context) => showModalBottomSheet<Item>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _AddItemSheet(),
    );

Future<Customer?> showAddCustomerSheet(BuildContext context) => showModalBottomSheet<Customer>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => const _AddCustomerSheet(),
    );

class _AddItemSheet extends StatefulWidget {
  const _AddItemSheet();

  @override
  State<_AddItemSheet> createState() => _AddItemSheetState();
}

class _AddItemSheetState extends State<_AddItemSheet> {
  final _name = TextEditingController();
  final _price = TextEditingController();
  String _icon = kItemIcons.keys.first;
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _price.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = context.tr('err.name'));
      return;
    }
    final cents = _price.text.trim().isEmpty ? 0 : parseCents(_price.text);
    if (cents == null) {
      setState(() => _error = context.tr('err.price'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = context.repo;
      final id = await repo.addItem(name: name, icon: _icon, defaultPriceCents: cents);
      final item = await repo.getItem(id);
      if (!mounted) return;
      Navigator.of(context).pop(item);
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
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle(context.tr('sale.addItem')),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(labelText: context.tr('sale.itemName'), fillColor: const Color(0xFFF4F4F1)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _price,
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: amountFormatters,
              decoration: InputDecoration(labelText: context.tr('sale.defaultPrice'), fillColor: const Color(0xFFF4F4F1)),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                for (final e in kItemIcons.entries)
                  GestureDetector(
                    onTap: () => setState(() => _icon = e.key),
                    child: Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: _icon == e.key ? AppColors.yellow : const Color(0xFFF1F1EE),
                        shape: BoxShape.circle,
                        border: _icon == e.key ? Border.all(color: AppColors.ink, width: 2) : null,
                      ),
                      child: Icon(e.value, color: AppColors.ink),
                    ),
                  ),
              ],
            ),
            ErrorText(_error),
            const SizedBox(height: 16),
            PrimaryButton(label: context.tr('common.save'), busy: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}

class _AddCustomerSheet extends StatefulWidget {
  const _AddCustomerSheet();

  @override
  State<_AddCustomerSheet> createState() => _AddCustomerSheetState();
}

class _AddCustomerSheetState extends State<_AddCustomerSheet> {
  final _name = TextEditingController();
  final _phone = TextEditingController();
  String? _error;
  bool _busy = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = context.tr('err.name'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final repo = context.repo;
      final id = await repo.addCustomer(name: name, phone: _phone.text);
      final customer = await repo.getCustomer(id);
      if (!mounted) return;
      Navigator.of(context).pop(customer);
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
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SectionTitle(context.tr('sale.newCustomer')),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: context.tr('sale.customerName'), fillColor: const Color(0xFFF4F4F1)),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _phone,
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(labelText: context.tr('sale.customerPhone'), fillColor: const Color(0xFFF4F4F1)),
            ),
            ErrorText(_error),
            const SizedBox(height: 16),
            PrimaryButton(label: context.tr('common.save'), busy: _busy, onPressed: _save),
          ],
        ),
      ),
    );
  }
}
