import 'package:biydaalt/bank_pdf_import.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reads Khan Bank PDF text and ignores statement totals', () {
    final result = parseBankPdfText(
      'ХААН БАНК\n'
      'Депозит дансны дэлгэрэнгүй хуулга\n'
      'Валютын төрөл: MNT\n'
      'Гүйлгээний огноо Салбар Эхний үлдэгдэл '
      'Кредит гүйлгээ Дебит гүйлгээ\n'
      '2026-12-01 12:27:45 5008 28780.18 0 -5000.00\n'
      'Нийт дүн: 0 5000.00\n',
    );

    expect(result.issues, isEmpty);
    expect(result.entries, hasLength(1));
    expect(result.entries.single.date, DateTime(2026, 12, 1, 12, 27, 45));
    expect(result.entries.single.title, 'Банкны зарлага');
    expect(result.entries.single.amount, -5000);
  });

  test('reads separate PDF text lines and preserves stable re-import IDs', () {
    const text =
        'Гүйлгээний огноо\nСалбар\nЭхний үлдэгдэл\n'
        'Кредит гүйлгээ\nДебит гүйлгээ\n'
        '2026-12-01 12:27:45\n5008\n28780.18\n0\n-5000.00\n'
        '2026-12-02 13:15:00\n5008\n23780.18\n7000.00\n0\n';
    final first = parseBankPdfText(text);
    final second = parseBankPdfText(text);

    expect(first.issues, isEmpty);
    expect(first.entries.map((entry) => entry.amount), [-5000, 7000]);
    expect(
      first.entries.map((entry) => entry.id),
      second.entries.map((entry) => entry.id),
    );
  });

  test('explains scanned and unsupported PDF text', () {
    expect(() => parseBankPdfText(''), throwsFormatException);
    expect(() => parseBankPdfText('ХААН БАНК\nХуулга'), throwsFormatException);
    expect(
      () => parseBankPdfText('Кредит гүйлгээ Дебит гүйлгээ\nНийт дүн: 0 0'),
      throwsFormatException,
    );
  });
}
