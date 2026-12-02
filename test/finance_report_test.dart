import 'package:biydaalt/finance_models.dart';
import 'package:biydaalt/finance_report.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  FinanceEntry entry(DateTime date, int amount, {String title = 'Тест'}) =>
      FinanceEntry(
        id: date.toIso8601String(),
        title: title,
        category: 'Хүнс',
        amount: amount,
        date: date,
      );

  test(
    'report includes both date boundaries and totals only selected rows',
    () {
      final report = FinanceReport(
        [
          entry(DateTime(2026, 10, 1), 1000),
          entry(DateTime(2026, 10, 31, 23, 59, 59), -300),
          entry(DateTime(2026, 11), 5000),
          entry(DateTime(2026, 9, 30, 23, 59, 59), -700),
        ],
        from: DateTime(2026, 10),
        through: DateTime(2026, 10, 31),
      );

      expect(report.entries.map((entry) => entry.amount), [-300, 1000]);
      expect(report.income, 1000);
      expect(report.expenses, 300);
      expect(report.balance, 700);
      expect(report.fileName, 'finance-report-2026-10-01_2026-10-31.csv');
    },
  );

  test('CSV preserves Mongolian text, escapes fields and includes totals', () {
    final report = FinanceReport([
      entry(DateTime(2026, 10, 1), 1000, title: 'Цалин, "үндсэн"'),
      entry(DateTime(2026, 10, 2), -300, title: '=1+1\nДэлгүүр'),
    ]);

    expect(
      report.toCsv(),
      '\uFEFF"Огноо","Гүйлгээний утга","Ангилал","Төлбөрийн хэрэгсэл",'
      '"Орлого","Зарлага","Дүн"\r\n'
      '"2026-10-02","\'=1+1\nДэлгүүр","Хүнс","Карт",0,300,-300\r\n'
      '"2026-10-01","Цалин, ""үндсэн""","Хүнс","Карт",1000,0,1000\r\n'
      '"","Нийт","","",1000,300,700\r\n',
    );
  });
}
