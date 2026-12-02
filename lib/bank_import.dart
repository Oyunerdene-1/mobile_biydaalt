import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:csv/csv.dart';

import 'finance_models.dart';

typedef BankImportIssue = ({int row, String message});

class BankImportPreview {
  BankImportPreview(List<FinanceEntry> entries, List<BankImportIssue> issues)
    : entries = List.unmodifiable(entries),
      issues = List.unmodifiable(issues);

  final List<FinanceEntry> entries;
  final List<BankImportIssue> issues;
}

enum _Column {
  date,
  title,
  amount,
  credit,
  debit,
  currency,
  category,
  method,
  reference,
}

const _headers = {
  _Column.date: [
    'огноо',
    'гүйлгээний огноо',
    'гүйлгээний огноо цаг',
    'гүйлгээ хийсэн огноо',
    'бүртгэсэн огноо',
    'date',
    'transaction date',
    'transaction datetime',
    'posting date',
  ],
  _Column.title: [
    'гүйлгээний утга',
    'утга',
    'тайлбар',
    'гүйлгээний тайлбар',
    'гүйлгээний дэлгэрэнгүй',
    'гүйлгээний мэдээлэл',
    'description',
    'transaction description',
    'memo',
    'details',
    'narrative',
  ],
  _Column.amount: [
    'дүн',
    'мөнгөн дүн',
    'гүйлгээний дүн',
    'amount',
    'transaction amount',
  ],
  _Column.credit: [
    'орлого',
    'орлогын дүн',
    'орсон дүн',
    'кредит',
    'кредит гүйлгээ',
    'credit',
    'credit amount',
    'deposit',
  ],
  _Column.debit: [
    'зарлага',
    'зарлагын дүн',
    'гарсан дүн',
    'дебит',
    'дебит гүйлгээ',
    'debit',
    'debit amount',
    'withdrawal',
  ],
  _Column.currency: [
    'валют',
    'валютын код',
    'мөнгөн тэмдэгт',
    'currency',
    'currency code',
    'ccy',
  ],
  _Column.category: ['ангилал', 'category'],
  _Column.method: ['төлбөрийн хэрэгсэл', 'payment method'],
  _Column.reference: [
    'гүйлгээний дугаар',
    'баримтын дугаар',
    'reference',
    'transaction id',
    'reference number',
  ],
};

final _headerUnits = RegExp(
  r'\s*\((?:mnt|₮|төгрөг|төг)\)',
  caseSensitive: false,
);
final _headerSeparators = RegExp(r'[_\s/:]+');
final _datePattern = RegExp(
  r'^(\d{1,4})([-./])(\d{1,2})\2(\d{1,4})(?:[ T](\d{1,2}):(\d{2})(?::(\d{2})(?:\.\d+)?)?)?$',
);
final _moneyPattern = RegExp(r'^([+-]?)(\d+|\d{1,3}(?:,\d{3})+)(?:\.(\d+))?$');
final _decimalComma = RegExp(r'^[-+]?\d+,\d{1,2}$');
final _moneySpaces = RegExp(r'[ \u00a0\u202f]');
final _spaceGroupedAmount = RegExp(
  r'^[-+]?\d{1,3}(?:[ \u00a0\u202f]\d{3})+(?:[.,]\d+)?$',
);
final _currencyLabel = RegExp(
  r'^(mnt|₮|төгрөг|төг)\s*|\s*(mnt|₮|төгрөг|төг)$',
  caseSensitive: false,
);

BankImportPreview parseBankStatement(List<int> bytes) {
  final content = _decodeStatement(bytes);

  // Some exports start with an account or statement-period heading.
  for (final delimiter in [null, ',', ';', '\t']) {
    try {
      final rows = Csv(
        autoDetect: delimiter == null,
        fieldDelimiter: delimiter ?? ',',
        skipEmptyLines: false,
      ).decode(content);
      final preview = _parseRowsWithHeader(rows);
      if (preview != null) return preview;
    } on FormatException {
      // An export may contain metadata before the header. Try another delimiter.
    }
  }
  throw _missingColumns;
}

const _missingColumns = FormatException(
  'Огноо ба Дүн (эсвэл Кредит гүйлгээ, Дебит гүйлгээ) гэсэн баганууд олдсонгүй.',
);

/// Reads an already decoded spreadsheet table, including rows before the header.
BankImportPreview parseBankRows(List<List<dynamic>> rows) {
  final preview = _parseRowsWithHeader(rows);
  if (preview != null) return preview;
  throw _missingColumns;
}

BankImportPreview? _parseRowsWithHeader(List<List<dynamic>> rows) {
  for (var i = 0; i < rows.length; i++) {
    if (rows[i].length < 3) continue;
    final columns = _columnIndexes(rows[i]);
    if (columns.containsKey(_Column.date) &&
        (columns.containsKey(_Column.title) ||
            (columns.containsKey(_Column.credit) &&
                columns.containsKey(_Column.debit))) &&
        [
          _Column.amount,
          _Column.credit,
          _Column.debit,
        ].any(columns.containsKey)) {
      return _readEntries(rows, i, columns);
    }
  }
  return null;
}

String _decodeStatement(List<int> bytes) {
  if (bytes.length >= 2 &&
      ((bytes[0] == 0xff && bytes[1] == 0xfe) ||
          (bytes[0] == 0xfe && bytes[1] == 0xff))) {
    if (bytes.length.isOdd) {
      throw const FormatException('CSV файлын UTF-16 өгөгдөл дутуу байна.');
    }
    final littleEndian = bytes[0] == 0xff;
    final codeUnits = <int>[];
    for (var i = 2; i < bytes.length; i += 2) {
      codeUnits.add(
        littleEndian
            ? bytes[i] | (bytes[i + 1] << 8)
            : (bytes[i] << 8) | bytes[i + 1],
      );
    }
    return String.fromCharCodes(codeUnits);
  }
  try {
    return utf8.decode(bytes);
  } on FormatException {
    throw const FormatException(
      'Файлыг CSV UTF-8 эсвэл UTF-16 форматаар хадгалаад дахин сонгоно уу.',
    );
  }
}

Map<_Column, int> _columnIndexes(List<dynamic> row) {
  final normalized = row
      .map(
        (value) => value
            .toString()
            .trim()
            .toLowerCase()
            .replaceAll(_headerUnits, '')
            .replaceAll(_headerSeparators, ' ')
            .trim(),
      )
      .toList();
  final indexes = <_Column, int>{};
  for (final column in _headers.entries) {
    final index = normalized.indexWhere(column.value.contains);
    if (index >= 0) indexes[column.key] = index;
  }
  return indexes;
}

BankImportPreview _readEntries(
  List<List<dynamic>> rows,
  int headerIndex,
  Map<_Column, int> columns,
) {
  final entries = <FinanceEntry>[];
  final issues = <BankImportIssue>[];
  final occurrences = <String, int>{};
  for (var i = headerIndex + 1; i < rows.length; i++) {
    final row = rows[i];
    if (row.every((cell) => cell.toString().trim().isEmpty)) continue;
    String field(_Column column) {
      final index = columns[column];
      return index == null || index >= row.length
          ? ''
          : _fieldText(row[index], date: column == _Column.date);
    }

    final rawTitle = field(_Column.title);
    final dateText = field(_Column.date);
    if ((dateText.isEmpty &&
            ['нийт', 'total'].contains(rawTitle.toLowerCase())) ||
        dateText.toLowerCase().startsWith('нийт') ||
        dateText.toLowerCase().startsWith('total')) {
      continue;
    }
    final date = _parseDate(dateText);
    if (row.length > rows[headerIndex].length) {
      issues.add((
        row: i + 1,
        message: 'Баганын тоо толгой мөртэй таарахгүй байна.',
      ));
      continue;
    }
    if (date == null ||
        (columns.containsKey(_Column.title) && rawTitle.isEmpty)) {
      issues.add((
        row: i + 1,
        message: 'Огноо эсвэл гүйлгээний утга буруу байна.',
      ));
      continue;
    }
    if (![
      '',
      'mnt',
      '₮',
      'төг',
      'төгрөг',
    ].contains(field(_Column.currency).toLowerCase())) {
      issues.add((
        row: i + 1,
        message: 'Төгрөгөөр хийгдсэн гүйлгээ оруулна уу.',
      ));
      continue;
    }

    final signed = field(_Column.amount);
    final credit = _parseAmount(field(_Column.credit));
    final debit = _parseAmount(field(_Column.debit));
    final amount = signed.isNotEmpty
        ? _parseAmount(signed)
        : credit == null || debit == null || (credit != 0 && debit != 0)
        ? null
        : credit.abs() - debit.abs();
    if (amount == null || amount == 0) {
      issues.add((
        row: i + 1,
        message: 'Орлого эсвэл зарлагын дүн буруу байна.',
      ));
      continue;
    }

    final title = rawTitle.isNotEmpty
        ? rawTitle
        : amount > 0
        ? 'Банкны орлого'
        : 'Банкны зарлага';

    final reference = field(_Column.reference);
    final key = sha256
        .convert(
          utf8.encode(
            jsonEncode([date.toIso8601String(), title, amount, reference]),
          ),
        )
        .toString();
    // Preserve repeated transactions within a statement while making a re-import idempotent.
    final occurrence = occurrences.update(
      key,
      (count) => count + 1,
      ifAbsent: () => 1,
    );
    final category = field(_Column.category);
    final method = field(_Column.method);
    entries.add(
      FinanceEntry(
        id: 'bank_${key}_$occurrence',
        title: title,
        category: category.isEmpty
            ? (amount > 0 ? 'Орлого' : 'Бусад')
            : category,
        amount: amount,
        date: date,
        paymentMethod: method.isEmpty ? 'Банкны хуулга' : method,
      ),
    );
  }
  return BankImportPreview(entries, issues);
}

String _fieldText(dynamic value, {required bool date}) {
  if (value == null) return '';
  if (date) {
    if (value is DateTime) return value.toIso8601String();
    if (value is num && value >= 20000 && value < 100000) {
      final milliseconds =
          (value * Duration.millisecondsPerDay).round();
      return DateTime(1899, 12, 30)
          .add(Duration(milliseconds: milliseconds))
          .toIso8601String();
    }
  }
  return value.toString().trim();
}

DateTime? _parseDate(String text) {
  final match = _datePattern.firstMatch(text);
  if (match == null) return null;
  final first = match[1]!;
  final last = match[4]!;
  final yearFirst = first.length == 4;
  if (yearFirst ? last.length > 2 : last.length != 4 || first.length > 2) {
    return null;
  }
  final year = int.parse(yearFirst ? first : last);
  final month = int.parse(match[3]!);
  final day = int.parse(yearFirst ? last : first);
  final hour = int.parse(match[5] ?? '0');
  final minute = int.parse(match[6] ?? '0');
  final second = int.parse(match[7] ?? '0');
  final result = DateTime(year, month, day, hour, minute, second);
  return year > 0 &&
          result.year == year &&
          result.month == month &&
          result.day == day &&
          hour < 24 &&
          minute < 60 &&
          second < 60
      ? result
      : null;
}

int? _parseAmount(String text) {
  if (text.isEmpty) return 0;
  var normalized = text
      .replaceAll(_currencyLabel, '')
      .trim()
      .replaceAll('−', '-');
  if (normalized.startsWith('(') && normalized.endsWith(')')) {
    normalized = '-${normalized.substring(1, normalized.length - 1)}';
  }
  if (_moneySpaces.hasMatch(normalized)) {
    if (!_spaceGroupedAmount.hasMatch(normalized)) return null;
    normalized = normalized.replaceAll(_moneySpaces, '');
  }
  if (_decimalComma.hasMatch(normalized)) {
    normalized = normalized.replaceAll(',', '.');
  }
  final match = _moneyPattern.firstMatch(normalized);
  if (match == null) return null;
  final whole = int.tryParse(match[2]!.replaceAll(',', ''));
  // Stay within the exact integer range common to native Dart and the web.
  const maxExactInteger = 9007199254740991;
  if (whole == null || whole > maxExactInteger) return null;
  final fraction = match[3];
  final rounded =
      whole + (fraction != null && fraction.codeUnitAt(0) >= 53 ? 1 : 0);
  if (rounded > maxExactInteger) return null;
  return match[1] == '-' ? -rounded : rounded;
}
