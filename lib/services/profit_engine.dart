import '../data/enums.dart';

enum PeriodType { today, week, month }

class ProfitSummary {
  const ProfitSummary({
    required this.revenueCents,
    required this.costOfGoodsCents,
    required this.operatingExpensesCents,
    required this.withdrawalsCents,
    required this.moneyOwedCents,
  });

  final int revenueCents;
  final int costOfGoodsCents;
  final int operatingExpensesCents;
  final int withdrawalsCents; // shown separately, never deducted (BR2)
  final int moneyOwedCents; // shown separately, not cash in hand (BR3)

  /// BR1: profit = revenue - cost of goods - operating expenses.
  int get profitCents => revenueCents - costOfGoodsCents - operatingExpensesCents;
  bool get isLoss => profitCents < 0;
}

class ProfitEngine {
  /// Pure function: the same code feeds the dashboard and the PDF (FR5, FR8).
  static ProfitSummary calculate({
    required Iterable<int> saleTotalsCents,
    required Iterable<({ExpenseCategory category, int cents})> expenses,
    int moneyOwedCents = 0,
  }) {
    final revenue = saleTotalsCents.fold<int>(0, (a, b) => a + b);
    var cogs = 0, opex = 0, withdrawals = 0;
    for (final e in expenses) {
      switch (e.category) {
        case ExpenseCategory.stockPurchase:
          cogs += e.cents;
        case ExpenseCategory.operating:
          opex += e.cents;
        case ExpenseCategory.personalWithdrawal:
          withdrawals += e.cents;
      }
    }
    return ProfitSummary(
      revenueCents: revenue,
      costOfGoodsCents: cogs,
      operatingExpensesCents: opex,
      withdrawalsCents: withdrawals,
      moneyOwedCents: moneyOwedCents,
    );
  }

  /// Half-open range [from, to). Weeks start on Monday.
  static ({DateTime from, DateTime to}) rangeFor(PeriodType type, DateTime now) {
    final today = DateTime(now.year, now.month, now.day);
    switch (type) {
      case PeriodType.today:
        return (from: today, to: today.add(const Duration(days: 1)));
      case PeriodType.week:
        final start = today.subtract(Duration(days: today.weekday - 1));
        return (from: start, to: start.add(const Duration(days: 7)));
      case PeriodType.month:
        return (
          from: DateTime(now.year, now.month, 1),
          to: DateTime(now.year, now.month + 1, 1),
        );
    }
  }
}
