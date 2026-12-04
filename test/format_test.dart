import 'package:flutter_test/flutter_test.dart';
import 'package:kadiri_biz/app/format.dart';
import 'package:kadiri_biz/app/strings.dart';

void main() {
  test('formatKes shows whole amounts without decimals', () {
    expect(formatKes(135000), 'KES 1,350');
    expect(formatKes(135050), 'KES 1,350.50');
    expect(formatKes(5), 'KES 0.05');
    expect(formatKes(0), 'KES 0');
  });

  test('parseCents accepts valid money and rejects bad input', () {
    expect(parseCents('1,350.5'), 135050);
    expect(parseCents('100'), 10000);
    expect(parseCents('0'), 0);
    expect(parseCents(''), null);
    expect(parseCents('abc'), null);
    expect(parseCents('12.345'), null);
  });

  test('parseQuantity', () {
    expect(parseQuantity('2.5'), 2.5);
    expect(parseQuantity('0'), null);
    expect(parseQuantity('x'), null);
  });

  test('English and Kiswahili have exactly the same keys', () {
    expect(Strings.keysFor('sw'), Strings.keysFor('en'));
  });

  test('placeholders are filled in', () {
    expect(Strings.of('en', 'lock.wrong', {'n': '3'}), 'Wrong PIN. 3 tries left.');
  });
}
