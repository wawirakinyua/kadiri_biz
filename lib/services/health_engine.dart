import 'profit_engine.dart';

enum HealthLevel { noData, good, caution, danger }

/// One line of advice. [key] is a text key in strings.dart and [params] fill
/// its {placeholders}. Money amounts are given in cents.
class HealthReason {
  const HealthReason(this.key, {this.cents, this.otherCents, this.percent});
  final String key;
  final int? cents;
  final int? otherCents;
  final int? percent;
}

class HealthReport {
  const HealthReport(this.level, this.reasons);
  final HealthLevel level;
  final List<HealthReason> reasons;
}

/// Red, amber or green light for the business, from the last 7 days compared
/// with the 7 days before. The rules are simple on purpose so a trader can
/// understand them and a lecturer can check them.
///
/// RED    a loss, or customers owe more than a whole week of sales.
/// AMBER  thin profit margin, a lot of credit outstanding, personal withdrawals
///        bigger than profit, or profit or sales falling sharply.
/// GREEN  none of the above and the business made a profit.
class HealthEngine {
  static const double thinMargin = 0.10; // profit below 10% of sales
  static const double goodMargin = 0.20; // profit above 20% of sales
  static const double owedWarn = 0.50; // credit above half a week of sales
  static const double owedDanger = 1.00; // credit above a full week of sales
  static const double profitDrop = 0.20; // 20% lower than the week before
  static const double salesDrop = 0.30; // 30% lower than the week before

  static HealthReport evaluate({required ProfitSummary current, required ProfitSummary previous}) {
    final c = current;
    final noActivity = c.revenueCents == 0 && c.costOfGoodsCents == 0 && c.operatingExpensesCents == 0;
    if (noActivity) return const HealthReport(HealthLevel.noData, []);

    final danger = <HealthReason>[];
    final caution = <HealthReason>[];
    final good = <HealthReason>[];

    final profit = c.profitCents;
    final revenue = c.revenueCents;
    final margin = revenue > 0 ? profit / revenue : 0.0;

    // ---- red
    if (profit < 0) {
      danger.add(HealthReason('health.loss', cents: -profit));
    }
    if (revenue > 0 && c.moneyOwedCents >= revenue * owedDanger) {
      danger.add(HealthReason('health.owedHigh', cents: c.moneyOwedCents));
    }

    // ---- amber
    if (profit >= 0 && revenue > 0 && margin < thinMargin) {
      caution.add(HealthReason('health.lowMargin', percent: (margin * 100).round()));
    }
    if (revenue > 0 &&
        c.moneyOwedCents >= revenue * owedWarn &&
        c.moneyOwedCents < revenue * owedDanger) {
      caution.add(HealthReason('health.owedGrowing', cents: c.moneyOwedCents));
    }
    if (c.withdrawalsCents > 0 && profit >= 0 && c.withdrawalsCents > profit) {
      caution.add(HealthReason('health.withdrawHigh', cents: c.withdrawalsCents, otherCents: profit));
    }
    final p = previous;
    if (p.profitCents > 0 && profit < p.profitCents * (1 - profitDrop)) {
      caution.add(HealthReason('health.profitDown', percent: _drop(p.profitCents, profit)));
    }
    if (p.revenueCents > 0 && revenue < p.revenueCents * (1 - salesDrop)) {
      caution.add(HealthReason('health.salesDown', percent: _drop(p.revenueCents, revenue)));
    }

    // ---- green notes (shown only when nothing is wrong)
    if (profit > 0) good.add(HealthReason('health.goodProfit', cents: profit));
    if (revenue > 0 && margin >= goodMargin) {
      good.add(HealthReason('health.goodMargin', percent: (margin * 100).round()));
    }
    if (p.profitCents > 0 && profit >= p.profitCents * 1.10) {
      good.add(HealthReason('health.profitUp', percent: ((profit / p.profitCents - 1) * 100).round()));
    }

    if (danger.isNotEmpty) return HealthReport(HealthLevel.danger, [...danger, ...caution]);
    if (caution.isNotEmpty) return HealthReport(HealthLevel.caution, caution);
    if (profit > 0) return HealthReport(HealthLevel.good, good);
    // Sales and costs cancel out exactly: nothing is wrong, but nothing is earned either.
    return HealthReport(HealthLevel.caution, [HealthReason('health.lowMargin', percent: 0)]);
  }

  static int _drop(int before, int now) => (((before - now) / before) * 100).round();
}
