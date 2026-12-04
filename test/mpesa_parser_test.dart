import 'package:flutter_test/flutter_test.dart';
import 'package:kadiri_biz/data/enums.dart';
import 'package:kadiri_biz/services/mpesa_parser.dart';

void main() {
  final at = DateTime(2026, 11, 12, 15, 45);

  test('money received from a person', () {
    final t = MpesaParser.parse(
      'SK12AB34CD Confirmed. You have received Ksh1,500.00 from JOHN KAMAU 0712345678 on 12/11/26 at 3:45 PM. New M-PESA balance is Ksh12,345.00.',
      at,
    )!;
    expect(t.code, 'SK12AB34CD');
    expect(t.kind, MpesaKind.received);
    expect(t.amountCents, 150000);
    expect(t.name, 'John Kamau');
    expect(t.phone, '0712345678');
  });

  test('money received with a hidden phone number', () {
    final t = MpesaParser.parse(
      'TBC4XYZ12A Confirmed.You have received Ksh500.00 from JANE WANJIKU 0722***456 on 3/11/26 at 11:02 AM. New M-PESA balance is Ksh2,000.00.',
      at,
    )!;
    expect(t.amountCents, 50000);
    expect(t.name, 'Jane Wanjiku');
    expect(MpesaParser.phoneKey(t.phone), null);
  });

  test('money sent, paid and airtime', () {
    expect(
      MpesaParser.parse('SK12AB34CD Confirmed. Ksh200.00 sent to MARY WANJIKU 0722345678 on 12/11/26 at 3:45 PM.', at)!.kind,
      MpesaKind.sent,
    );
    final paid = MpesaParser.parse('SK12AB34CD Confirmed. Ksh350.00 paid to NAIVAS SUPERMARKET. on 12/11/26 at 3:45 PM.', at)!;
    expect(paid.kind, MpesaKind.paid);
    expect(paid.name, 'Naivas Supermarket');
    expect(
      MpesaParser.parse('SK12AB34CD confirmed. You bought Ksh50.00 of airtime on 12/11/26 at 3:45 PM.', at)!.kind,
      MpesaKind.airtime,
    );
  });

  test('messages we do not record are ignored', () {
    expect(MpesaParser.parse('Your M-PESA balance is Ksh1,234.00', at), null);
    expect(MpesaParser.parse('Win big with Safaricom! Dial *544# today', at), null);
    expect(MpesaParser.parse('SK12AB34CD Confirmed. on 12/11/26 at 3:45 PM Withdraw Ksh2,000.00 from 123456 - AGENT', at), null);
  });

  test('phone numbers match in any format', () {
    expect(MpesaParser.phoneKey('0712345678'), '712345678');
    expect(MpesaParser.phoneKey('+254712345678'), '712345678');
    expect(MpesaParser.phoneKey('254712345678'), '712345678');
  });
}
