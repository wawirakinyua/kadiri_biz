import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../app/strings.dart';
import '../app/theme.dart';
import '../data/database.dart';
import '../data/enums.dart';
import 'sheets.dart';
import 'widgets.dart';

/// Three steps: pick the item, choose how they paid, check and save.
class SaleScreen extends StatefulWidget {
  const SaleScreen({super.key});

  @override
  State<SaleScreen> createState() => _SaleScreenState();
}

class _SaleScreenState extends State<SaleScreen> {
  int _step = 0;
  Item? _item;
  PaymentMode? _mode;
  Customer? _customer;
  final _qty = TextEditingController(text: '1');
  final _price = TextEditingController();
  String? _error;
  bool _busy = false;
  late final Stream<List<Item>> _items;
  late final Stream<List<Customer>> _customers;

  @override
  void initState() {
    super.initState();
    final repo = AppScope.read(context).services.repo;
    _items = repo.watchItems();
    _customers = repo.watchCustomers();
  }

  @override
  void dispose() {
    _qty.dispose();
    _price.dispose();
    super.dispose();
  }

  void _pickItem(Item item) {
    setState(() {
      _item = item;
      _error = null;
      if (item.defaultPriceCents > 0) _price.text = plainAmount(item.defaultPriceCents);
    });
  }

  Future<void> _addItem() async {
    final item = await showAddItemSheet(context);
    if (item != null && mounted) _pickItem(item);
  }

  void _bump(double delta) {
    final q = (parseQuantity(_qty.text) ?? 0) + delta;
    if (q <= 0) return;
    setState(() => _qty.text = formatQty(q));
  }

  void _toPayment() {
    FocusScope.of(context).unfocus();
    if (_item == null) {
      setState(() => _error = context.tr('err.pickItem'));
      return;
    }
    if (parseQuantity(_qty.text) == null) {
      setState(() => _error = context.tr('err.qty'));
      return;
    }
    final price = parseCents(_price.text);
    if (price == null || price <= 0) {
      setState(() => _error = context.tr('err.price'));
      return;
    }
    setState(() {
      _error = null;
      _step = 1;
    });
  }

  void _choose(PaymentMode mode) {
    setState(() {
      _mode = mode;
      _customer = null;
      if (mode != PaymentMode.credit) _step = 2;
    });
  }

  Future<void> _addCustomer() async {
    final c = await showAddCustomerSheet(context);
    if (c != null && mounted) {
      setState(() {
        _customer = c;
        _step = 2;
      });
    }
  }

  Future<void> _save() async {
    final item = _item;
    final mode = _mode;
    final qty = parseQuantity(_qty.text);
    final price = parseCents(_price.text);
    if (item == null || mode == null || qty == null || price == null || price <= 0) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await context.repo.recordSale(
        itemId: item.id,
        quantity: qty,
        unitPriceCents: price,
        mode: mode,
        customerId: _customer?.id,
      );
      if (!mounted) return;
      showMsg(context, context.tr('sale.saved'));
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
      title: context.tr('sale.title'),
      onBack: _step == 0
          ? null
          : () => setState(() {
                _step--;
                _error = null;
              }),
      child: switch (_step) {
        0 => _stepItem(context),
        1 => _stepPayment(context),
        _ => _stepConfirm(context),
      },
    );
  }

  Widget _stepItem(BuildContext context) {
    final tileWidth = (MediaQuery.of(context).size.width - 40 - 24) / 3;
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        SectionTitle(context.tr('sale.step1')),
        StreamBuilder<List<Item>>(
          stream: _items,
          builder: (context, snap) {
            final items = snap.data ?? const <Item>[];
            return Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final i in items)
                  SizedBox(
                    width: tileWidth,
                    child: AppCard(
                      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                      color: _item?.id == i.id ? AppColors.yellowSoft : Colors.white,
                      borderColor: _item?.id == i.id ? AppColors.ink : null,
                      onTap: () => _pickItem(i),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconBubble(icon: iconFor(i.icon)),
                          const SizedBox(height: 8),
                          Text(i.name, maxLines: 2, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                        ],
                      ),
                    ),
                  ),
                SizedBox(
                  width: tileWidth,
                  child: AppCard(
                    padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
                    onTap: _addItem,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const IconBubble(icon: Icons.add_rounded, bg: Color(0xFFF1F1EE)),
                        const SizedBox(height: 8),
                        Text(context.tr('sale.addItem'), maxLines: 2, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13)),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            RoundIconButton(icon: Icons.remove_rounded, onTap: () => _bump(-1)),
            const SizedBox(width: 12),
            Expanded(
              child: TextField(
                controller: _qty,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: amountFormatters,
                style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
                decoration: InputDecoration(labelText: context.tr('sale.qty')),
              ),
            ),
            const SizedBox(width: 12),
            RoundIconButton(icon: Icons.add_rounded, onTap: () => _bump(1)),
          ],
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _price,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          inputFormatters: amountFormatters,
          style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800),
          decoration: InputDecoration(labelText: context.tr('sale.price')),
        ),
        ErrorText(_error),
        const SizedBox(height: 20),
        PrimaryButton(label: context.tr('common.next'), onPressed: _toPayment),
      ],
    );
  }

  Widget _stepPayment(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        SectionTitle(context.tr('sale.step2')),
        OptionCard(
          icon: Icons.payments_rounded,
          label: context.tr('pay.cash'),
          selected: _mode == PaymentMode.cash,
          onTap: () => _choose(PaymentMode.cash),
        ),
        const SizedBox(height: 12),
        OptionCard(
          icon: Icons.phone_android_rounded,
          label: context.tr('pay.mpesa'),
          selected: _mode == PaymentMode.mpesa,
          onTap: () => _choose(PaymentMode.mpesa),
        ),
        const SizedBox(height: 12),
        OptionCard(
          icon: Icons.menu_book_rounded,
          label: context.tr('pay.credit'),
          selected: _mode == PaymentMode.credit,
          onTap: () => _choose(PaymentMode.credit),
        ),
        if (_mode == PaymentMode.credit) ...[
          const SizedBox(height: 24),
          SectionTitle(context.tr('sale.pickCustomer')),
          StreamBuilder<List<Customer>>(
            stream: _customers,
            builder: (context, snap) {
              final customers = snap.data ?? const <Customer>[];
              return Column(
                children: [
                  for (final c in customers)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: AppCard(
                        padding: const EdgeInsets.all(14),
                        onTap: () => setState(() {
                          _customer = c;
                          _step = 2;
                        }),
                        child: Row(
                          children: [
                            CircleAvatar(
                              backgroundColor: AppColors.yellow,
                              child: Text(initialOf(c.name), style: const TextStyle(color: AppColors.ink, fontWeight: FontWeight.w800)),
                            ),
                            const SizedBox(width: 12),
                            Expanded(child: Text(c.name, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16))),
                          ],
                        ),
                      ),
                    ),
                  const SizedBox(height: 6),
                  PrimaryButton(label: context.tr('sale.newCustomer'), icon: Icons.person_add_alt_1_rounded, onPressed: _addCustomer),
                ],
              );
            },
          ),
        ],
      ],
    );
  }

  Widget _stepConfirm(BuildContext context) {
    final item = _item;
    final qty = parseQuantity(_qty.text) ?? 0;
    final price = parseCents(_price.text) ?? 0;
    final total = (qty * price).round();
    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      children: [
        SectionTitle(context.tr('sale.step3')),
        AppCard(
          child: Column(
            children: [
              if (item != null) IconBubble(icon: iconFor(item.icon), size: 64),
              const SizedBox(height: 10),
              Text(item?.name ?? '', style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text('${formatQty(qty)} x ${formatKes(price)}', style: const TextStyle(color: AppColors.muted)),
              const Divider(height: 28),
              _line(context.tr('sale.total'), formatKes(total), big: true),
              const SizedBox(height: 8),
              _line(context.tr(modeKey(_mode ?? PaymentMode.cash)), _customer?.name ?? ''),
            ],
          ),
        ),
        ErrorText(_error),
        const SizedBox(height: 20),
        PrimaryButton(label: context.tr('sale.save'), icon: Icons.check_rounded, busy: _busy, onPressed: _save),
      ],
    );
  }

  Widget _line(String label, String value, {bool big = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: big ? 18 : 15, fontWeight: FontWeight.w700)),
        Flexible(
          child: Text(
            value,
            textAlign: TextAlign.end,
            style: TextStyle(fontSize: big ? 24 : 15, fontWeight: FontWeight.w900),
          ),
        ),
      ],
    );
  }
}
