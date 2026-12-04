import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../app/format.dart';
import '../app/strings.dart';
import 'profit_engine.dart';

/// Builds the PDF statement on the phone (FR8). No network is used.
class ReportService {
  static Future<String> buildStatement({
    required ProfitSummary summary,
    required PeriodType period,
    required String lang,
    required String businessName,
    required String ownerName,
    DateTime? now,
  }) async {
    String t(String key) => Strings.of(lang, key);

    final stamp = now ?? DateTime.now();
    final range = ProfitEngine.rangeFor(period, stamp);
    final lastDay = range.to.subtract(const Duration(days: 1));
    final periodText = period == PeriodType.today
        ? formatDate(range.from)
        : '${formatDate(range.from)} ${t('pdf.to')} ${formatDate(lastDay)}';

    pw.Widget line(String label, int cents, {bool bold = false}) {
      final weight = bold ? pw.FontWeight.bold : pw.FontWeight.normal;
      return pw.Padding(
        padding: const pw.EdgeInsets.symmetric(vertical: 6),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Expanded(child: pw.Text(label, style: pw.TextStyle(fontSize: 12, fontWeight: weight))),
            pw.Text(formatKes(cents), style: pw.TextStyle(fontSize: 12, fontWeight: weight)),
          ],
        ),
      );
    }

    pw.Widget info(String label, String value) => pw.Padding(
          padding: const pw.EdgeInsets.symmetric(vertical: 2),
          child: pw.Text('$label: $value', style: const pw.TextStyle(fontSize: 11)),
        );

    final periodWord = t(period == PeriodType.today
        ? 'period.today'
        : period == PeriodType.week
            ? 'period.week'
            : 'period.month');
    final doc = pw.Document(title: 'KADIRI BIZ Statement $periodWord', creator: 'KADIRI BIZ');
    doc.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(40),
        build: (pw.Context context) => pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: [
            pw.Text('KADIRI BIZ', style: const pw.TextStyle(fontSize: 24, fontWeight: pw.FontWeight.bold)),
            pw.Text(t('pdf.title'), style: const pw.TextStyle(fontSize: 14)),
            pw.SizedBox(height: 18),
            if (businessName.isNotEmpty) info(t('pdf.business'), businessName),
            if (ownerName.isNotEmpty) info(t('pdf.owner'), ownerName),
            info(t('pdf.period'), periodText),
            info(t('pdf.generated'), formatDate(stamp)),
            pw.SizedBox(height: 14),
            pw.Divider(),
            line(t('rep.revenue'), summary.revenueCents),
            line(t('rep.cogs'), summary.costOfGoodsCents),
            line(t('rep.opex'), summary.operatingExpensesCents),
            pw.Divider(),
            line(summary.isLoss ? t('home.loss') : t('home.profit'), summary.profitCents.abs(), bold: true),
            pw.SizedBox(height: 18),
            pw.Text(t('rep.notIncluded'), style: const pw.TextStyle(fontSize: 12, fontWeight: pw.FontWeight.bold)),
            line(t('rep.withdraw'), summary.withdrawalsCents),
            line(t('rep.owed'), summary.moneyOwedCents),
            pw.SizedBox(height: 24),
            pw.Text(t('pdf.note'), style: const pw.TextStyle(fontSize: 9, color: PdfColors.grey700)),
          ],
        ),
      ),
    );

    final dir = await getTemporaryDirectory();
    final name = 'KADIRI BIZ Statement $periodWord ${formatDate(stamp)}.pdf';
    final file = File(p.join(dir.path, name));
    await file.writeAsBytes(await doc.save());
    return file.path;
  }
}
