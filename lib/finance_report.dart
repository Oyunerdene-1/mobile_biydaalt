import 'finance_models.dart';

class FinanceReport {
  FinanceReport(Iterable<FinanceEntry> entries, {this.from, this.through})
    : entries = List.unmodifiable(
        entries.where((entry) {
          final date = _calendarDate(entry.date);
          return (from == null || !date.isBefore(_calendarDate(from))) &&
              (through == null || !date.isAfter(_calendarDate(through)));
        }).toList()..sort((a, b) => b.date.compareTo(a.date)),
      );

  final List<FinanceEntry> entries;
  final DateTime? from;
  final DateTime? through;

  int get income => entries.fold(
    0,
    (sum, entry) => entry.isIncome ? sum + entry.amount : sum,
  );
  int get expenses => entries.fold(
    0,
    (sum, entry) => entry.isIncome ? sum : sum - entry.amount,
  );
  int get balance => income - expenses;

  String get fileName => from == null || through == null
      ? 'finance-report.csv'
      : 'finance-report-${formatReportDate(from!)}_${formatReportDate(through!)}.csv';

  String toCsv() {
    final rows = [
      [
        'Огноо',
        'Гүйлгээний утга',
        'Ангилал',
        'Төлбөрийн хэрэгсэл',
        'Орлого',
        'Зарлага',
        'Дүн',
      ],
      for (final entry in entries)
        [
          formatReportDate(entry.date),
          entry.title,
          entry.category,
          entry.paymentMethod,
          entry.isIncome ? entry.amount : 0,
          entry.isIncome ? 0 : -entry.amount,
          entry.amount,
        ],
      ['', 'Нийт', '', '', income, expenses, balance],
    ];
    final csv = StringBuffer('\uFEFF');
    for (final row in rows) {
      csv
        ..write(row.map(_csvCell).join(','))
        ..write('\r\n');
    }
    return csv.toString();
  }
}

DateTime _calendarDate(DateTime date) =>
    DateTime(date.year, date.month, date.day);

String formatReportDate(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

final _spreadsheetFormulaPrefix = RegExp(r'^[\t\r\n]|^[\s\uFEFF]*[=+\-@]');

String _csvCell(Object value) {
  if (value is int) return value.toString();
  final text = value as String;
  final safeText = _spreadsheetFormulaPrefix.hasMatch(text) ? "'$text" : text;
  return '"${safeText.replaceAll('"', '""')}"';
}
