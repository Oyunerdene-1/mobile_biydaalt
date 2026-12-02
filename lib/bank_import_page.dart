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
  String? fileName;
  String? error;
  BankImportPreview? preview;

  Future<void> _pickStatement() async {
    if (picking || importing) return;
    setState(() => picking = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['csv'],
      );
      if (file == null || !mounted) return;
      setState(() {
        fileName = file.name;
        preview = null;
        error = null;
      });
      final bytes = await file.readAsBytes();
      if (!mounted) return;
      final result = parseBankStatement(bytes);
      setState(() => preview = result);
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
    if (importing || picking) return;
    setState(() {
      importing = true;
      error = null;
    });
    try {
      final count = await widget.store.importEntries(entries);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('$count гүйлгээ бүртгэгдлээ.')));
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
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        PageHeading(
          eyebrow: 'ГҮЙЛГЭЭ',
          title: 'Банкны хуулга',
          subtitle: 'Хуулгаа сонгоод бүртгэх гүйлгээгээ урьдчилж харна уу.',
          action: FilledButton.icon(
            onPressed: picking || importing ? null : _pickStatement,
            icon: const Icon(Icons.upload_file_outlined),
            label: const Text('CSV файл сонгох'),
          ),
        ),
        const SizedBox(height: 20),
        AppPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'CSV UTF-8 файлд огноо, гүйлгээний утга, эерэг эсвэл сөрөг дүн оруулна. Орлого, зарлагын тусдаа багана ашиглаж болно.',
              ),
              const SizedBox(height: 8),
              const Text(
                'Жишээ огноо 2026-12-01. Төгрөгийн бутархай дүнг бүхэлчилнэ.',
              ),
              if (fileName != null) ...[
                const SizedBox(height: 12),
                Text(
                  fileName!,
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
              if (error != null) ...[
                const SizedBox(height: 12),
                Text(
                  error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
              if (result != null) ...[
                const SizedBox(height: 12),
                Text(
                  '${pending.length} шинэ, $duplicates бүртгэлтэй, ${result.issues.length} алдаатай',
                ),
                if (pending.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: picking || importing
                        ? null
                        : () => _import(pending),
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
                  'Урьдчилсан харагдац',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
                for (final entry in pending.take(20))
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
                    trailing: Text(formatMoney(entry.amount, sign: true)),
                  ),
                if (pending.length > 20)
                  Text('Бусад ${pending.length - 20} гүйлгээ'),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
