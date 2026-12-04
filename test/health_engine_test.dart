import 'package:flutter_test/flutter_test.dart';
import 'package:kadiri_biz/services/health_engine.dart';
import 'package:kadiri_biz/services/profit_engine.dart';

ProfitSummary s(int rev, int cogs, int opex, {int wd = 0, int owed = 0}) => ProfitSummary(
      revenueCents: rev,
      costOfGoodsCents: cogs,
      operatingExpensesCents: opex,
      withdrawalsCents: wd,
      moneyOwedCents: owed,
    );

HealthLevel level(ProfitSummary cur, [ProfitSummary? prev]) =>
    HealthEngine.evaluate(current: cur, previous: prev ?? s(0, 0, 0)).level;

void main() {
  test('no records means no light yet', () => expect(level(s(0, 0, 0)), HealthLevel.noData));
  test('healthy business is green', () => expect(level(s(100000, 60000, 10000)), HealthLevel.good));
  test('a loss is red', () => expect(level(s(50000, 40000, 20000)), HealthLevel.danger));
  test('credit above a week of sales is red', () => expect(level(s(100000, 50000, 10000, owed: 120000)), HealthLevel.danger));
  test('thin margin is amber', () => expect(level(s(100000, 80000, 15000)), HealthLevel.caution));
  test('withdrawals above profit are amber', () => expect(level(s(100000, 50000, 10000, wd: 60000)), HealthLevel.caution));
  test('profit falling sharply is amber', () => expect(level(s(100000, 60000, 10000), s(120000, 50000, 10000)), HealthLevel.caution));
  test('profit growing is green', () => expect(level(s(150000, 80000, 10000), s(100000, 60000, 10000)), HealthLevel.good));
}
