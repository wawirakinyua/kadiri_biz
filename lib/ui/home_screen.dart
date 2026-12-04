import 'dart:async';

import 'package:flutter/material.dart';

import '../app/app_state.dart';
import '../app/format.dart';
import '../app/strings.dart';
import '../app/theme.dart';
import '../data/repository.dart';
import '../services/health_engine.dart';
import '../services/profit_engine.dart';
import 'credit_screens.dart';
import 'expense_screen.dart';
import 'lock_screen.dart';
import 'mpesa_screen.dart';
import 'reports_screen.dart';
import 'sale_screen.dart';
import 'settings_screen.dart';
import 'widgets.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  ProfitSummary _today = const ProfitSummary(
    revenueCents: 0,
    costOfGoodsCents: 0,
    operatingExpensesCents: 0,
    withdrawalsCents: 0,
    moneyOwedCents: 0,
  );
  List<ActivityEntry> _recent = const [];
  String _name = '';
  int _mpesaPending = 0;
  HealthReport? _health;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _load();
  }

  Future<void> _load() async {
    final repo = AppScope.read(context).services.repo;
    final s = await repo.summary(PeriodType.today);
    final recent = await repo.recentActivity(limit: 6);
    final p = await repo.profile();
    if (!mounted) return;
    setState(() {
      _today = s;
      _recent = recent;
      _name = p.ownerName.isNotEmpty ? p.ownerName : p.businessName;
    });
    unawaited(_loadExtras());
  }

  /// Health light, new M-PESA messages and a quiet backup. None of these can
  /// stop the home screen from showing, so every failure is swallowed.
  Future<void> _loadExtras() async {
    final svc = AppScope.read(context).services;
    final now = DateTime.now();
    HealthReport? health;
    var pending = 0;
    try {
      final current = await svc.repo.summaryBetween(now.subtract(const Duration(days: 7)), now);
      final previous = await svc.repo
          .summaryBetween(now.subtract(const Duration(days: 14)), now.subtract(const Duration(days: 7)));
      health = HealthEngine.evaluate(current: current, previous: previous);
    } catch (_) {}
    try {
      await svc.mpesa.scan();
      pending = await svc.repo.pendingMpesaCount();
    } catch (_) {}
    if (mounted) {
      setState(() {
        _health = health;
        _mpesaPending = pending;
      });
    }
    unawaited(svc.sync.syncQuietly());
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) _load();
  }

  void _lock() {
    AppScope.of(context).unlocked = false;
    Navigator.of(context).pushAndRemoveUntil(fadeRoute(const LockScreen()), (route) => false);
  }

  @override
  Widget build(BuildContext context) {
    return SoftBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 28),
              children: [
                _header(context),
                const SizedBox(height: 18),
                _summaryCard(context),
                const SizedBox(height: 16),
                if (_health != null && _health!.level != HealthLevel.noData) ...[
                  _healthCard(context, _health!),
                  const SizedBox(height: 12),
                ],
                if (_mpesaPending > 0) ...[
                  _mpesaBanner(context),
                  const SizedBox(height: 12),
                ],
                _saleTile(context),
                const SizedBox(height: 12),
                GridView.count(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.25,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  children: [
                    _ActionTile(
                      icon: Icons.payments_rounded,
                      bg: AppColors.redSoft,
                      fg: AppColors.red,
                      label: context.tr('btn.expense'),
                      onTap: () => _open(const ExpenseScreen()),
                    ),
                    _ActionTile(
                      icon: Icons.menu_book_rounded,
                      bg: AppColors.yellowSoft,
                      fg: AppColors.ink,
                      label: context.tr('btn.credit'),
                      onTap: () => _open(const CreditScreen()),
                    ),
                    _ActionTile(
                      icon: Icons.bar_chart_rounded,
                      bg: AppColors.greenSoft,
                      fg: AppColors.green,
                      label: context.tr('btn.reports'),
                      onTap: () => _open(const ReportsScreen()),
                    ),
                    _ActionTile(
                      icon: Icons.settings_rounded,
                      bg: const Color(0xFFE9E9F7),
                      fg: const Color(0xFF5B5BD6),
                      label: context.tr('btn.settings'),
                      onTap: () => _open(const SettingsScreen()),
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                SectionTitle(context.tr('home.recent')),
                _recentList(context),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context) {
    return Row(
      children: [
        CircleAvatar(
          radius: 22,
          backgroundColor: AppColors.yellow,
          child: Text(initialOf(_name), style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink)),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(context.tr('home.hello'), style: const TextStyle(fontSize: 13, color: AppColors.muted)),
              Text(
                _name.isEmpty ? 'KADIRI BIZ' : _name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        IconButton(
          onPressed: _lock,
          icon: const Icon(Icons.lock_outline_rounded),
          style: IconButton.styleFrom(backgroundColor: Colors.white),
        ),
      ],
    );
  }

  Widget _summaryCard(BuildContext context) {
    final s = _today;
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.yellow,
        borderRadius: BorderRadius.circular(28),
        boxShadow: const [BoxShadow(color: Color(0x33FFB800), blurRadius: 24, offset: Offset(0, 10))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(context.tr('home.today'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const Spacer(),
              Text(formatDate(DateTime.now()), style: const TextStyle(fontSize: 13)),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              ProfitBadge(profitCents: s.profitCents),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.tr(s.isLoss ? 'home.loss' : 'home.profit'), style: const TextStyle(fontSize: 14)),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        formatKes(s.profitCents.abs()),
                        style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(child: _miniStat(context.tr('home.sales'), formatKes(s.revenueCents))),
              const SizedBox(width: 10),
              Expanded(child: _miniStat(context.tr('home.owed'), formatKes(s.moneyOwedCents))),
            ],
          ),
        ],
      ),
    );
  }

  String _reasonText(BuildContext context, HealthReason r) {
    return context.tr(r.key, {
      'amount': formatKes(r.cents ?? 0),
      'profit': formatKes(r.otherCents ?? 0),
      'pct': '${r.percent ?? 0}%',
    });
  }

  /// Traffic light for the business: red, amber or green, with the reasons.
  Widget _healthCard(BuildContext context, HealthReport report) {
    const amber = Color(0xFFF5A623);
    const off = Color(0xFFE6E6E2);
    final level = report.level;
    final headlineKey = switch (level) {
      HealthLevel.good => 'health.good',
      HealthLevel.caution => 'health.caution',
      _ => 'health.danger',
    };
    final headlineColor = switch (level) {
      HealthLevel.good => AppColors.green,
      HealthLevel.caution => const Color(0xFFB36F00),
      _ => AppColors.red,
    };
    Widget lamp(Color on, bool lit) => Container(
          width: 20,
          height: 20,
          margin: const EdgeInsets.symmetric(vertical: 3),
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: lit ? on : off,
            boxShadow: lit ? [BoxShadow(color: on, blurRadius: 10, spreadRadius: 1)] : null,
          ),
        );
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(20)),
            child: Column(
              children: [
                lamp(AppColors.red, level == HealthLevel.danger),
                lamp(amber, level == HealthLevel.caution),
                lamp(AppColors.green, level == HealthLevel.good),
              ],
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(context.tr(headlineKey), style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: headlineColor)),
                Text(context.tr('health.period'), style: const TextStyle(fontSize: 11, color: AppColors.muted)),
                const SizedBox(height: 8),
                for (final r in report.reasons.take(3))
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(_reasonText(context, r), style: const TextStyle(fontSize: 13, height: 1.35)),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _mpesaBanner(BuildContext context) {
    return AppCard(
      color: AppColors.yellowSoft,
      onTap: () => _open(const MpesaScreen()),
      child: Row(
        children: [
          const IconBubble(icon: Icons.sms_rounded, size: 44),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              context.tr('mpesa.banner', {'n': '$_mpesaPending'}),
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
          const Icon(Icons.chevron_right_rounded, color: AppColors.muted),
        ],
      ),
    );
  }

  Widget _miniStat(String label, String value) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(color: const Color(0x66FFFFFF), borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Widget _saleTile(BuildContext context) {
    return GestureDetector(
      onTap: () => _open(const SaleScreen()),
      child: Container(
        padding: const EdgeInsets.all(18),
        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(24)),
        child: Row(
          children: [
            const IconBubble(icon: Icons.add_shopping_cart_rounded, size: 54),
            const SizedBox(width: 16),
            Expanded(
              child: Text(
                context.tr('btn.sale'),
                style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.w800),
              ),
            ),
            const Icon(Icons.arrow_forward_rounded, color: Colors.white),
          ],
        ),
      ),
    );
  }

  Widget _recentList(BuildContext context) {
    if (_recent.isEmpty) {
      return AppCard(
        child: Text(context.tr('home.none'), style: const TextStyle(color: AppColors.muted)),
      );
    }
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Column(
        children: [
          for (var i = 0; i < _recent.length; i++) ...[
            _ActivityTile(entry: _recent[i]),
            if (i < _recent.length - 1) const Divider(height: 1, color: Color(0xFFEEEEEA)),
          ],
        ],
      ),
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.bg,
    required this.fg,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final Color bg;
  final Color fg;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          IconBubble(icon: icon, bg: bg, fg: fg, size: 52),
          const SizedBox(height: 10),
          Text(label, textAlign: TextAlign.center, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({required this.entry});
  final ActivityEntry entry;

  @override
  Widget build(BuildContext context) {
    final isSale = entry.isSale;
    final title = isSale
        ? (entry.title.isEmpty ? context.tr('btn.sale') : entry.title)
        : (entry.title.isEmpty ? context.tr(categoryKey(entry.category!)) : entry.title);
    final subtitle = isSale
        ? '${formatDateTime(entry.at)}, ${context.tr(modeKey(entry.mode!))}'
        : '${formatDateTime(entry.at)}, ${context.tr(categoryKey(entry.category!))}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          IconBubble(
            icon: isSale ? iconFor(entry.iconName ?? '') : Icons.north_east_rounded,
            bg: isSale ? AppColors.greenSoft : AppColors.redSoft,
            fg: isSale ? AppColors.green : AppColors.red,
            size: 42,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
                Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${isSale ? '+' : '-'}${formatKes(entry.amountCents)}',
            style: TextStyle(fontWeight: FontWeight.w800, color: isSale ? AppColors.green : AppColors.red),
          ),
        ],
      ),
    );
  }
}
