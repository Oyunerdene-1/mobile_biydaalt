import 'dart:convert';

import 'package:biydaalt/bank_import.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  BankImportPreview parse(String text) => parseBankStatement(utf8.encode(text));

  List<int> utf16Bytes(String text, {required bool littleEndian}) => [
    if (littleEndian) ...[0xff, 0xfe] else ...[0xfe, 0xff],
    for (final unit in text.codeUnits)
      if (littleEndian) ...[
        unit & 0xff,
        unit >> 8,
      ] else ...[
        unit >> 8,
        unit & 0xff,
      ],
  ];

  test('reads BOM, Mongolian headers, quoted text, and signed MNT', () {
    final result = parse(
      '\ufeffОгноо,Гүйлгээний утга,Дүн (₮),Валют\r\n'
      '2026-12-01,"Цалин, 12 сар","1,350,200.00",MNT\r\n'
      '2026-12-02,"Үдийн ""хоол""\nАжил",-18000,₮\r\n',
    );

    expect(result.issues, isEmpty);
    expect(result.entries.map((entry) => entry.amount), [1350200, -18000]);
    expect(result.entries.last.title, 'Үдийн "хоол"\nАжил');
    expect(result.entries.last.date, DateTime(2026, 12, 2));
  });

  test('reads separated debit and credit amounts after metadata', () {
    final result = parse(
      'Statement for December\n'
      'Date;Description;Credit;Debit\n'
      '01.12.2026;Salary;1 250,75;\n'
      '02.12.2026 13:14:15;Lunch;;850,30\n',
    );

    expect(result.issues, isEmpty);
    expect(result.entries.map((entry) => entry.amount), [1251, -850]);
    expect(result.entries.last.date, DateTime(2026, 12, 2, 13, 14, 15));
  });

  test('reads bank headers and fractional-second dates from UTF-16 CSV', () {
    const csv =
        'Хуулгын хугацаа;2026-12\r\n'
        'Гүйлгээний огноо/цаг;Гүйлгээний дэлгэрэнгүй;Орлого;Зарлага\r\n'
        '2026-12-02 13:14:15.000;Дэлгүүр;;12500\r\n';
    for (final littleEndian in [true, false]) {
      final result = parseBankStatement(
        utf16Bytes(csv, littleEndian: littleEndian),
      );
      expect(result.issues, isEmpty);
      expect(result.entries.single.title, 'Дэлгүүр');
      expect(result.entries.single.amount, -12500);
      expect(result.entries.single.date, DateTime(2026, 12, 2, 13, 14, 15));
    }
  });

  test('reads Khan Bank credit/debit CSV without a description column', () {
    final result = parse(
      'Депозит дансны дэлгэрэнгүй хуулга\n'
      'Гүйлгээний огноо,Салбар,Эхний үлдэгдэл,Кредит гүйлгээ,Дебит гүйлгээ\n'
      '2026-12-01 12:27:45,5008,28780.18,0,-5000.00\n'
      'Нийт дүн:,,,0,5000.00\n',
    );

    expect(result.issues, isEmpty);
    expect(result.entries, hasLength(1));
    expect(result.entries.single.title, 'Банкны зарлага');
    expect(result.entries.single.amount, -5000);
    expect(result.entries.single.date, DateTime(2026, 12, 1, 12, 27, 45));
  });

  test('re-import IDs are stable and preserve repeated transactions', () {
    const header = 'Date,Description,Amount,Reference\n';
    const repeated = '2026/12/01,Coffee,-8000,\n';
    final first = parse('$header$repeated$repeated');
    final second = parse('$header$repeated$repeated');

    expect(first.entries.map((entry) => entry.id).toSet(), hasLength(2));
    expect(
      second.entries.map((entry) => entry.id),
      first.entries.map((entry) => entry.id),
    );
  });

  test('keeps valid rows and reports malformed and foreign currency rows', () {
    final result = parse(
      'Date,Description,Amount,Currency\n'
      '2026-02-30,Invalid date,18000,MNT\n'
      '2026-12-02,Wrong currency,150,USD\n'
      '2026-12-03,Invalid amount,unknown,MNT\n'
      '2026-12-04,Unquoted thousands,100,000,MNT\n'
      '2026-12-05,Good,-1000,MNT\n',
    );

    expect(result.issues.map((issue) => issue.row), [2, 3, 4, 5]);
    expect(result.entries.single.title, 'Good');
  });

  test('can re-read exported report entries and skips the totals row', () {
    final result = parse(
      'Огноо,Гүйлгээний утга,Ангилал,Төлбөрийн хэрэгсэл,Орлого,Зарлага,Дүн\n'
      '2026-12-01,Хүнс,Хоол,Карт,0,12500,-12500\n'
      ',Нийт,,,0,12500,-12500\n',
    );

    expect(result.issues, isEmpty);
    expect(result.entries.single.category, 'Хоол');
    expect(result.entries.single.paymentMethod, 'Карт');
    expect(result.entries.single.amount, -12500);
  });

  test('rejects missing required columns and malformed UTF-8', () {
    expect(() => parse('Date,Reference,Currency\n'), throwsFormatException);
    expect(() => parseBankStatement([255, 254, 128]), throwsFormatException);
    expect(() => parseBankStatement([255, 254, 65]), throwsFormatException);
  });
}
