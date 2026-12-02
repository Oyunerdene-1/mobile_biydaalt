import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'bank_import.dart';
import 'dashboard.dart';
import 'finance_models.dart';
import 'finance_store.dart';

class BankImportPage extends StatefulWidget {
  const BankImportPage({super.key, required this.store});

  final FinanceStore store;

  @override
  State<BankImportPage> createState() => _BankImportPageState();
}

class _BankImportPageState extends State<BankImportPage> {
  bool picking = false;
  bool importing = false;
  bool savingTemplate = false;
  bool showAll = false;
  String? fileName;
  String? error;
  int? savedCount;
  BankImportPreview? preview;
  bool get busy => picking || importing || savingTemplate;

  Future<void> _saveTemplate() async {
    if (busy) return;
    setState(() => savingTemplate = true);
    try {
      await FilePicker.saveFile(
        dialogTitle: 'CSV загвар хадгалах',
        fileName: 'bank-statement-template.csv',
        mimeType: 'text/csv',
        bytes: utf8.encode('\uFEFFОгноо,Гүйлгээний утга,Дүн\r\n'),
      );
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('CSV загварыг хадгалж чадсангүй.')),
        );
      }
    } finally {
      if (mounted) setState(() => savingTemplate = false);
    }
  }

  Future<void> _pickStatement() async {
    if (busy) return;
    setState(() => picking = true);
    try {
      final file = await FilePicker.pickFile(type: FileType.any);
      if (file == null || !mounted) return;
      setState(() {
        fileName = file.name;
        preview = null;
        error = null;
        savedCount = null;
        showAll = false;
      });
      if (!file.name.toLowerCase().endsWith('.csv')) {
        throw const FormatException('CSV өргөтгөлтэй файл сонгоно уу.');
      }
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      if (bytes.isEmpty) {
        throw const FormatException('Сонгосон CSV файл хоосон байна.');
      }
      final result = parseBankStatement(bytes);
      setState(() {
        preview = result;
        if (result.entries.isEmpty) {
          error = result.issues.isEmpty
              ? 'CSV файлд гүйлгээний мөр алга. Толгой мөрийн доор гүйлгээ оруулна уу.'
              : 'Унших боломжтой гүйлгээ олдсонгүй. Доорх алдаатай мөрүүдийг шалгана уу.';
        }
      });
    } on FormatException catch (exception) {
      if (mounted) setState(() => error = exception.message);
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Файлыг нээж чадсангүй. Дахин сонгоно уу.');
      }
    } finally {
      if (mounted) setState(() => picking = false);
    }
  }

  Future<void> _import(List<FinanceEntry> entries) async {
    if (busy) return;
    setState(() {
      importing = true;
      error = null;
    });
    try {
      final count = await widget.store.importEntries(entries);
      if (!mounted) return;
      setState(() => savedCount = (savedCount ?? 0) + count);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Зарим гүйлгээг хадгалж чадсангүй. Дахин оролдоход хадгалагдсан гүйлгээг алгасна.',
        );
      }
    } finally {
      if (mounted) setState(() => importing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final result = preview;
    final existingIds = widget.store.entries.map((entry) => entry.id).toSet();
    final pending =
        result?.entries
            .where((entry) => !existingIds.contains(entry.id))
            .toList() ??
        [];
    final duplicates = (result?.entries.length ?? 0) - pending.length;
    final saved = savedCount ?? 0;
    final alreadyImported =
        result != null &&
        result.entries.isNotEmpty &&
        pending.isEmpty &&
        savedCount == null;
    final visibleEntries = showAll ? pending : pending.take(20);
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        PageHeading(
          eyebrow: 'ГҮЙЛГЭЭ',
          title: 'Банкны хуулга',
          subtitle: 'Банкны хуулгаас гүйлгээ бүртгэх',
          action: FilledButton.icon(
            onPressed: busy ? null : _pickStatement,
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('CSV файл сонгох'),
          ),
        ),
        const SizedBox(height: 20),
        AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                childrenPadding: const EdgeInsets.only(bottom: 4),
                expandedCrossAxisAlignment: CrossAxisAlignment.start,
                leading: const Icon(Icons.help_outline),
                title: const Text('Хуулгаа хэрхэн бэлдэх вэ?'),
                children: [
                  const Text(
                    'Excel ашиглаж байвал CSV UTF-8 форматаар хадгална. PDF хуулгаа эхлээд CSV болгон хөрвүүлнэ.',
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Огноо (Жишээ нь 2026-12-01), гүйлгээний утга, дүн гэсэн багана хэрэглэнэ. Зарлагын дүнг сөрөг бичих эсвэл орлого, зарлагыг тусдаа баганад оруулна. Төгрөгийн бутархайг бүхэлчилнэ.',
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: busy ? null : _saveTemplate,
                    icon: const Icon(Icons.download_outlined),
                    label: const Text('CSV загвар татах'),
                  ),
                ],
              ),
              if (fileName != null) ...[
                const SizedBox(height: 12),
                Text(
                  fileName!,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
              if (picking || importing) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
              ],
              if (importing) ...[
                const SizedBox(height: 8),
                const Text('Гүйлгээг хадгалж байна…'),
              ],
              if (error != null || savedCount != null || alreadyImported) ...[
                const SizedBox(height: 12),
                Semantics(
                  liveRegion: true,
                  child: ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(
                      error != null
                          ? Icons.error_outline
                          : Icons.check_circle_outline,
                      color: error != null ? scheme.error : scheme.primary,
                    ),
                    title: Text(
                      error ??
                          (alreadyImported
                              ? 'Хуулгын бүх гүйлгээ өмнө нь бүртгэгдсэн байна.'
                              : saved > 0
                              ? '$saved гүйлгээ бүртгэгдлээ.'
                              : 'Хуулганы гүйлгээнүүд бүртгэлтэй байна.'),
                    ),
                  ),
                ),
              ],
              if (result != null) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    Chip(label: Text('${pending.length} шинэ')),
                    if (duplicates > saved)
                      Chip(label: Text('${duplicates - saved} өмнө бүртгэсэн')),
                    if (result.issues.isNotEmpty)
                      Chip(label: Text('${result.issues.length} алдаатай мөр')),
                  ],
                ),
                if (pending.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: busy ? null : () => _import(pending),
                    child: Text('${pending.length} гүйлгээ бүртгэх'),
                  ),
                ],
              ],
            ],
          ),
        ),
        if (result != null && result.issues.isNotEmpty) ...[
          const SizedBox(height: 16),
          AppPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Алдаатай бичлэгүүд',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                for (final issue in result.issues.take(10))
                  Text('${issue.row}. ${issue.message}'),
                if (result.issues.length > 10)
                  Text('Бусад ${result.issues.length - 10} алдаатай бичлэг'),
              ],
            ),
          ),
        ],
        if (pending.isNotEmpty) ...[
          const SizedBox(height: 16),
          AppPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Бүртгэх гүйлгээнүүд',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                for (final entry in visibleEntries)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      entry.title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      '${entry.date.year}.${entry.date.month}.${entry.date.day} · ${entry.category}',
                    ),
                    trailing: Text(
                      formatMoney(entry.amount, sign: true),
                      style: TextStyle(
                        color: entry.isIncome
                            ? const Color(0xFF287754)
                            : scheme.error,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                if (pending.length > 20)
                  TextButton(
                    onPressed: () => setState(() => showAll = !showAll),
                    child: Text(
                      showAll
                          ? 'Цөөн мөр харуулах'
                          : 'Бусад ${pending.length - 20} мөрийг харах',
                    ),
                  ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
