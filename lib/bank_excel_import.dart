import 'package:excel_plus/excel_plus.dart';

import 'bank_import.dart';

/// Reads the first worksheet containing a recognizable bank-statement table.
BankImportPreview parseBankSpreadsheet(List<int> bytes) {
  final Excel workbook;
  try {
    workbook = Excel.decodeBytes(bytes);
  } catch (_) {
    throw const FormatException(
      'Excel файлыг уншиж чадсангүй. .xlsx эсвэл .xls форматаар хадгалаад дахин сонгоно уу.',
    );
  }

  for (final sheetName in workbook.sheetOrder) {
    final sheet = workbook.tables[sheetName];
    if (sheet == null) continue;
    final rows = sheet.rows
        .map((row) => row.map(_cellContent).toList())
        .toList();
    try {
      return parseBankRows(rows);
    } on FormatException {
      // A workbook can have a cover sheet before the statement table.
    }
  }

  throw const FormatException(
    'Excel файлд Огноо ба Дүн (эсвэл Кредит гүйлгээ, Дебит гүйлгээ) гэсэн баганууд олдсонгүй.',
  );
}

Object _cellContent(Data? cell) {
  final value = cell?.value;
  return switch (value) {
    TextCellValue() => value.value,
    IntCellValue() => value.value,
    DoubleCellValue() => value.value,
    DateCellValue() => value.asDateTimeLocal(),
    DateTimeCellValue() => value.asDateTimeLocal(),
    BoolCellValue() => value.value,
    _ => cell?.displayText ?? '',
  };
}
