import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../app/theme.dart';
import '../services/profit_engine.dart';
import '../services/report_service.dart';
import 'widgets.dart';

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  PeriodType _period = PeriodType.today;
  ProfitSummary _s = const ProfitSummary(
    revenueCents: 0,
    costOfGoodsCents: 0,
    operatingExpensesCents: 0,
    withdrawalsCents: 0,
    moneyOwedCents: 0,
  );
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final repo = AppScope.read(context).services.repo;
    final s = await repo.summary(_period);
    if (!mounted) return;
    setState(() => _s = s);
  }

  void _setPeriod(PeriodType p) {
    if (p == _period) return;
    setState(() => _period = p);
    _load();
  }

  Future<void> _share() async {
    setState(() => _busy = true);
    try {
      final app = AppScope.of(context);
      final profile = await app.services.repo.profile();
      final path = await ReportService.buildStatement(
        summary: _s,
        period: _period,
        lang: app.lang,
        businessName: profile.businessName,
        ownerName: profile.ownerName,
      );
      if (!mounted) return;
      await Share.shareXFiles([XFile(path)], text: 'KADIRI BIZ');
    } catch (_) {
      if (mounted) showMsg(context, context.tr('rep.fail'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _chip(String key, PeriodType p) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: ChoiceChip(
          label: SizedBox(width: double.infinity, child: Text(context.tr(key), textAlign: TextAlign.center)),
          selected: _period == p,
          showCheckmark: false,
          selectedColor: AppColors.yellow,
          backgroundColor: Colors.white,
          onSelected: (_) => _setPeriod(p),
        ),
      ),
    );
  }

  Widget _row(String label, int cents, {bool bold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: TextStyle(fontSize: 15, fontWeight: bold ? FontWeight.w800 : FontWeight.w500))),
          Text(
            formatKes(cents),
            style: TextStyle(fontSize: 15, fontWeight: bold ? FontWeight.w900 : FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = _s;
    return ScreenScaffold(
      title: context.tr('rep.title'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Row(
            children: [
              _chip('period.today', PeriodType.today),
              _chip('period.week', PeriodType.week),
              _chip('period.month', PeriodType.month),
            ],
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Column(
              children: [
                Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(color: AppColors.yellow, borderRadius: BorderRadius.circular(28)),
                  child: Row(
                    children: [
                      ProfitBadge(profitCents: s.profitCents, size: 60),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(context.tr(s.isLoss ? 'home.loss' : 'home.profit'), style: const TextStyle(fontSize: 14)),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(formatKes(s.profitCents.abs()), style: const TextStyle(fontSize: 34, fontWeight: FontWeight.w900)),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    children: [
                      _row(context.tr('rep.revenue'), s.revenueCents, color: AppColors.green),
                      _row(context.tr('rep.cogs'), s.costOfGoodsCents, color: AppColors.red),
                      _row(context.tr('rep.opex'), s.operatingExpensesCents, color: AppColors.red),
                      const Divider(height: 20),
                      _row(context.tr(s.isLoss ? 'home.loss' : 'home.profit'), s.profitCents.abs(), bold: true),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(context.tr('rep.notIncluded'), style: const TextStyle(fontSize: 13, color: AppColors.muted, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 6),
                      _row(context.tr('rep.withdraw'), s.withdrawalsCents),
                      _row(context.tr('rep.owed'), s.moneyOwedCents),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                PrimaryButton(
                  label: context.tr('rep.share'),
                  icon: Icons.picture_as_pdf_rounded,
                  busy: _busy,
                  onPressed: _share,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
