import 'package:flutter_test/flutter_test.dart';
import 'package:kadiri_biz/data/enums.dart';
import 'package:kadiri_biz/services/profit_engine.dart';

void main() {
  test('BR1: profit = revenue - cost of goods - operating expenses', () {
    final s = ProfitEngine.calculate(
      saleTotalsCents: [20000, 5000],
      expenses: [
        (category: ExpenseCategory.stockPurchase, cents: 12000),
        (category: ExpenseCategory.operating, cents: 3000),
      ],
    );
    expect(s.revenueCents, 25000);
    expect(s.profitCents, 10000);
    expect(s.isLoss, false);
  });

  test('BR2: personal withdrawals are shown but never deducted', () {
    final s = ProfitEngine.calculate(
      saleTotalsCents: [10000],
      expenses: [(category: ExpenseCategory.personalWithdrawal, cents: 4000)],
    );
    expect(s.profitCents, 10000);
    expect(s.withdrawalsCents, 4000);
  });

  test('BR3: money owed does not change profit', () {
    final s = ProfitEngine.calculate(
      saleTotalsCents: [10000],
      expenses: [],
      moneyOwedCents: 7000,
    );
    expect(s.profitCents, 10000);
    expect(s.moneyOwedCents, 7000);
  });

  test('a negative result is a loss', () {
    final s = ProfitEngine.calculate(
      saleTotalsCents: [5000],
      expenses: [(category: ExpenseCategory.stockPurchase, cents: 9000)],
    );
    expect(s.profitCents, -4000);
    expect(s.isLoss, true);
  });

  test('week starts Monday; month rolls over December', () {
    final wed = DateTime(2026, 11, 11, 15);
    expect(ProfitEngine.rangeFor(PeriodType.week, wed).from, DateTime(2026, 11, 9));
    expect(ProfitEngine.rangeFor(PeriodType.month, DateTime(2026, 12, 5)).to,
        DateTime(2027, 1, 1));
  });
}
