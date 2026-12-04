import '../app/format.dart';
import '../data/enums.dart';

/// One M-PESA transaction read from an SMS.
class MpesaTx {
  const MpesaTx({
    required this.code,
    required this.kind,
    required this.amountCents,
    required this.at,
    this.name,
    this.phone,
  });
  final String code;
  final MpesaKind kind;
  final int amountCents;
  final DateTime at;
  final String? name;
  final String? phone;
}

/// Reads the text of Safaricom M-PESA confirmation messages.
/// It only understands messages that start with a 10 character transaction
/// code followed by "Confirmed". Anything else is ignored.
class MpesaParser {
  static const String _amt = r'(?:Ksh|KES)\.?\s*([\d,]+(?:\.\d{1,2})?)';
  static const String _end =
      r'(?=\s+on\s+\d{1,2}/\d{1,2}/\d{2,4}|\.\s+on\s+\d|\.\s+(?:New|Account|Your|Transaction|Earn|Amount)|\.?\s*$)';

  static final RegExp _code = RegExp(r'^\s*([A-Za-z0-9]{10})\s+confirmed', caseSensitive: false);
  static final RegExp _received1 =
      RegExp(r'you have received\s+' + _amt + r'\s+from\s+(.+?)' + _end, caseSensitive: false, dotAll: true);
  static final RegExp _received2 =
      RegExp(_amt + r'\s+received\s+from\s+(.+?)' + _end, caseSensitive: false, dotAll: true);
  static final RegExp _sent = RegExp(_amt + r'\s+sent\s+to\s+(.+?)' + _end, caseSensitive: false, dotAll: true);
  static final RegExp _paid = RegExp(_amt + r'\s+paid\s+to\s+(.+?)' + _end, caseSensitive: false, dotAll: true);
  static final RegExp _airtime = RegExp(r'you bought\s+' + _amt + r'\s+of\s+airtime', caseSensitive: false);
  static final RegExp _phoneToken = RegExp(r'^(?:\+?254|0|\*)[0-9*]{5,}$');

  /// Returns null when the message is not a transaction we record.
  /// [at] is the time the phone received the SMS.
  static MpesaTx? parse(String body, DateTime at) {
    final text = body.replaceAll(RegExp(r'\s+'), ' ').trim();
    final codeMatch = _code.firstMatch(text);
    if (codeMatch == null) return null;
    final code = codeMatch.group(1)!.toUpperCase();

    var kind = MpesaKind.received;
    var m = _received1.firstMatch(text) ?? _received2.firstMatch(text);
    if (m == null) {
      kind = MpesaKind.sent;
      m = _sent.firstMatch(text);
    }
    if (m == null) {
      kind = MpesaKind.paid;
      m = _paid.firstMatch(text);
    }
    if (m == null) {
      kind = MpesaKind.airtime;
      m = _airtime.firstMatch(text);
    }
    if (m == null) return null;

    final cents = parseCents(m.group(1) ?? '');
    if (cents == null || cents <= 0) return null;

    String? name;
    String? phone;
    if (m.groupCount >= 2 && m.group(2) != null) {
      final split = _splitParty(m.group(2)!.replaceAll(RegExp(r'\s+for account.*$', caseSensitive: false), ''));
      name = split.name;
      phone = split.phone;
    }
    return MpesaTx(code: code, kind: kind, amountCents: cents, at: at, name: name, phone: phone);
  }

  static ({String? name, String? phone}) _splitParty(String party) {
    final nameParts = <String>[];
    String? phone;
    for (final token in party.trim().split(RegExp(r'\s+'))) {
      if (token == '-' || token.isEmpty) continue;
      if (_phoneToken.hasMatch(token)) {
        phone ??= token;
      } else {
        nameParts.add(token);
      }
    }
    final name = nameParts.isEmpty ? null : _titleCase(nameParts.join(' '));
    return (name: name, phone: phone);
  }

  static String _titleCase(String s) => s
      .split(' ')
      .where((w) => w.isNotEmpty)
      .map((w) => w.length == 1 ? w.toUpperCase() : w[0].toUpperCase() + w.substring(1).toLowerCase())
      .join(' ');

  /// Last 9 digits of a phone number, used to match a payer to a saved
  /// customer. Returns null when the number is hidden with stars.
  static String? phoneKey(String? phone) {
    if (phone == null || phone.contains('*')) return null;
    final digits = phone.replaceAll(RegExp(r'\D'), '');
    if (digits.length < 9) return null;
    return digits.substring(digits.length - 9);
  }
}
