import 'dart:convert';
import 'dart:typed_data';

import 'package:biydaalt/bank_import_page.dart';
import 'package:biydaalt/finance_store.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

final class _MemoryFile extends PlatformFile {
  _MemoryFile(this.name, List<int> bytes) : _bytes = Uint8List.fromList(bytes);

  @override
  final String name;

  final Uint8List _bytes;

  @override
  Uri get uri => Uri.parse('memory:///$name');

  @override
  Never get xFile => throw UnimplementedError();

  @override
  int? lengthSync() => _bytes.length;

  @override
  Future<int?> length() async => _bytes.length;

  @override
  Future<Uint8List> readAsBytes() async => _bytes;

  @override
  Stream<Uint8List> readAsByteStream() => Stream.value(_bytes);
}

class _TestFilePicker extends FilePickerPlatform {
  PlatformFile? selected;
  FileType? requestedType;
  List<String>? requestedExtensions;

  @override
  Future<PlatformFile?> pickFile({
    String? dialogTitle,
    String? initialDirectory,
    FileType type = FileType.any,
    List<String>? allowedExtensions,
    Function(FilePickerStatus)? onFileLoading,
    int compressionQuality = 0,
    AndroidOptions androidOptions = const AndroidOptions(),
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    requestedType = type;
    requestedExtensions = allowedExtensions;
    return selected;
  }
}

void main() {
  testWidgets('CSV selection previews rows and explains invalid files', (
    tester,
  ) async {
    final originalPicker = FilePickerPlatform.instance;
    final picker = _TestFilePicker();
    FilePickerPlatform.instance = picker;
    addTearDown(() => FilePickerPlatform.instance = originalPicker);

    final store = FinanceStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: BankImportPage(store: store)),
      ),
    );

    Future<void> choose(_MemoryFile file) async {
      picker.selected = file;
      await tester.tap(find.text('CSV файл сонгох'));
      await tester.pumpAndSettle();
    }

    await choose(
      _MemoryFile(
        'statement.csv',
        utf8.encode('Огноо,Гүйлгээний утга,Дүн\n2026-12-01,Тест,1200\n'),
      ),
    );
    expect(picker.requestedType, FileType.any);
    expect(picker.requestedExtensions, isNull);
    expect(find.text('statement.csv'), findsOneWidget);
    expect(find.text('1 шинэ'), findsOneWidget);
    expect(find.text('1 гүйлгээ бүртгэх'), findsOneWidget);

    await choose(_MemoryFile('notes.txt', utf8.encode('not csv')));
    expect(find.text('notes.txt'), findsOneWidget);
    expect(find.text('CSV өргөтгөлтэй файл сонгоно уу.'), findsOneWidget);
    expect(find.text('1 гүйлгээ бүртгэх'), findsNothing);

    await choose(_MemoryFile('empty.csv', []));
    expect(find.text('empty.csv'), findsOneWidget);
    expect(find.text('Сонгосон CSV файл хоосон байна.'), findsOneWidget);
  });
}
