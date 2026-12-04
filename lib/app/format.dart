const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String _group(int n) {
  final s = n.toString();
  final buf = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
    buf.write(s[i]);
  }
  return buf.toString();
}

/// 135050 becomes "KES 1,350.50". Whole amounts show no decimals.
String formatKes(int cents, {bool symbol = true}) {
  final abs = cents.abs();
  final whole = abs ~/ 100;
  final frac = abs % 100;
  final body = frac == 0 ? _group(whole) : '${_group(whole)}.${frac.toString().padLeft(2, '0')}';
  final sign = cents < 0 ? '-' : '';
  return symbol ? '${sign}KES $body' : '$sign$body';
}

/// 135050 becomes "1350.50", used to fill text fields.
String plainAmount(int cents) {
  final whole = cents ~/ 100;
  final frac = cents % 100;
  return frac == 0 ? '$whole' : '$whole.${frac.toString().padLeft(2, '0')}';
}

/// Turns what the trader typed into cents. Returns null if it is not a valid amount.
int? parseCents(String input) {
  final t = input.trim().replaceAll(',', '').replaceAll(' ', '');
  if (!RegExp(r'^\d+(\.\d{1,2})?$').hasMatch(t)) return null;
  final parts = t.split('.');
  if (parts[0].length > 9) return null;
  final whole = int.parse(parts[0]);
  final frac = parts.length == 2 ? int.parse(parts[1].padRight(2, '0')) : 0;
  return whole * 100 + frac;
}

double? parseQuantity(String input) {
  final t = input.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d+(\.\d+)?$').hasMatch(t)) return null;
  final v = double.tryParse(t);
  if (v == null || v <= 0 || v > 1000000) return null;
  return v;
}

String formatQty(double q) => q == q.roundToDouble() ? q.toInt().toString() : q.toString();

String formatDate(DateTime d) => '${d.day} ${_months[d.month - 1]} ${d.year}';

String formatTime(DateTime d) =>
    '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';

String formatDateTime(DateTime d) => '${formatDate(d)}, ${formatTime(d)}';

String formatRemaining(Duration d) {
  final secs = d.inSeconds < 0 ? 0 : d.inSeconds;
  final m = (secs ~/ 60).toString().padLeft(2, '0');
  final s = (secs % 60).toString().padLeft(2, '0');
  return '$m:$s';
}

String initialOf(String s) {
  final t = s.trim();
  if (t.isEmpty) return '?';
  return String.fromCharCode(t.runes.first).toUpperCase();
}
