import 'dart:typed_data';

import 'package:pdfrx/pdfrx.dart';

import 'bank_import.dart';

final _creditHeader = RegExp(r'кредит\s+гүйлгээ', caseSensitive: false);
final _debitHeader = RegExp(r'дебит\s+гүйлгээ', caseSensitive: false);
final _dateTime = RegExp(
  r'(?<!\d)(\d{4}[-./]\d{1,2}[-./]\d{1,2}(?:[ T]\d{1,2}:\d{2}(?::\d{2}(?:\.\d+)?)?)?)(?!\d)',
);
final _number = RegExp(r'^[+-]?(?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d+)?$');

/// Extracts selectable text from a PDF, then previews its bank transactions.
Future<BankImportPreview> parseBankPdf(List<int> bytes) async {
  if (bytes.isEmpty) {
    throw const FormatException('Сонгосон PDF файл хоосон байна.');
  }

  await pdfrxFlutterInitialize();
  final PdfDocument document;
  try {
    document = await PdfDocument.openData(Uint8List.fromList(bytes));
  } catch (_) {
    throw const FormatException('PDF файлыг нээж чадсангүй. Зөв PDF файл сонгоно уу.');
  }

  try {
    final text = StringBuffer();
    for (final page in document.pages) {
      final pageText = await page.loadText();
      if (pageText != null) text.writeln(pageText.fullText);
    }
    return parseBankPdfText(text.toString());
  } finally {
    await document.dispose();
  }
}

/// Reads the credit/debit table in a text-based Khan Bank statement.
BankImportPreview parseBankPdfText(String text) {
  if (text.trim().isEmpty) {
    throw const FormatException(
      'PDF файлд унших текст алга. Зураг хэлбэрийн хуулгыг CSV болгон татаж оруулна уу.',
    );
  }

  final creditHeader = _creditHeader.firstMatch(text);
  final debitHeader = _debitHeader.firstMatch(text);
  if (creditHeader == null || debitHeader == null) {
    throw const FormatException(
      'PDF хуулгын Кредит гүйлгээ, Дебит гүйлгээ гэсэн баганууд олдсонгүй.',
    );
  }

  final bodyStart = creditHeader.end > debitHeader.end
      ? creditHeader.end
      : debitHeader.end;
  final body = text.substring(bodyStart);
  final dateMatches = _dateTime.allMatches(body).toList();
  final rows = <List<dynamic>>[
    ['Гүйлгээний огноо', 'Салбар', 'Эхний үлдэгдэл', 'Кредит гүйлгээ', 'Дебит гүйлгээ'],
  ];

  for (var i = 0; i < dateMatches.length; i++) {
    final match = dateMatches[i];
    final nextDate = i + 1 < dateMatches.length
        ? dateMatches[i + 1].start
        : body.length;
    final followingText = body.substring(match.end, nextDate);
    final values = followingText
        .split(RegExp(r'\s+'))
        .map((token) => token.trim().replaceAll(RegExp(r'[\u00a0\u202f]'), ''))
        .where(_number.hasMatch)
        .take(4)
        .toList();
    if (values.length != 4) continue;
    rows.add([match.group(1)!, ...values]);
  }

  if (rows.length == 1) {
    throw const FormatException(
      'PDF-ээс гүйлгээний мөр олдсонгүй. Хуулгаа CSV файлаар татаж оруулна уу.',
    );
  }
  return parseBankRows(rows);
}
