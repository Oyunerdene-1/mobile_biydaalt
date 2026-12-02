import 'dart:convert';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import 'dashboard.dart';
import 'finance_models.dart';
import 'finance_report.dart';
import 'finance_store.dart';

class FinanceReportPage extends StatefulWidget {
  const FinanceReportPage({super.key, required this.store});

  final FinanceStore store;

  @override
  State<FinanceReportPage> createState() => _FinanceReportPageState();
}

class _FinanceReportPageState extends State<FinanceReportPage> {
  DateTimeRange<DateTime>? _range;
  bool _saving = false;

  Future<void> _pickRange() async {
    final now = DateTime.now();
    final startYear = _range?.start.year ?? now.year;
    final endYear = _range?.end.year ?? now.year;
    var firstYear = startYear < now.year ? startYear : now.year;
    var lastYear = endYear > now.year ? endYear : now.year;
    for (final entry in widget.store.entries) {
      if (entry.date.year < firstYear) firstYear = entry.date.year;
      if (entry.date.year > lastYear) lastYear = entry.date.year;
    }
    final range = await showDateRangePicker(
      context: context,
      firstDate: DateTime(firstYear, 1, 1),
      lastDate: DateTime(lastYear, 12, 31),
      initialDateRange: _range,
      helpText: 'Тайлангийн хугацаа сонгох',
      saveText: 'Сонгох',
    );
    if (range != null && mounted) setState(() => _range = range);
  }

  Future<void> _save(FinanceReport report) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final file = await FilePicker.saveFile(
        dialogTitle: 'Тайлан хадгалах',
        fileName: report.fileName,
        mimeType: 'text/csv',
        bytes: utf8.encode(report.toCsv()),
      );
      if (file != null && mounted) _showMessage('CSV тайлан хадгалагдлаа.');
    } catch (_) {
      if (mounted) _showMessage('Тайланг хадгалж чадсангүй.');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.store,
      builder: (context, _) {
        final range = _range;
        final report = FinanceReport(
          widget.store.entries,
          from: range?.start,
          through: range?.end,
        );
        final padding = MediaQuery.sizeOf(context).width < 680 ? 16.0 : 34.0;
        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 1200),
            child: CustomScrollView(
              slivers: [
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(padding, padding, padding, 12),
                  sliver: SliverList.list(
                    children: [
                      PageHeading(
                        eyebrow: 'ОРЛОГО, ЗАРЛАГА',
                        title: 'Тайлан',
                        subtitle:
                            'Гүйлгээгээ хугацаагаар шүүж, CSV файлаар авна.',
                        action: FilledButton.icon(
                          onPressed: _saving || report.entries.isEmpty
                              ? null
                              : () => _save(report),
                          icon: const Icon(Icons.download_outlined),
                          label: Text(_saving ? 'Хадгалж байна…' : 'CSV татах'),
                        ),
                      ),
                      const SizedBox(height: 18),
                      Wrap(
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton.icon(
                            onPressed: _pickRange,
                            icon: const Icon(Icons.date_range_outlined),
                            label: Text(
                              range == null
                                  ? 'Хугацаа сонгох'
                                  : '${formatReportDate(range.start)} – '
                                        '${formatReportDate(range.end)}',
                            ),
                          ),
                          if (range != null)
                            TextButton(
                              onPressed: () => setState(() => _range = null),
                              child: const Text('Шүүлт арилгах'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      AppPanel(
                        child: Wrap(
                          spacing: 32,
                          runSpacing: 16,
                          children: [
                            _total(context, 'Орлого', report.income),
                            _total(context, 'Зарлага', report.expenses),
                            _total(context, 'Цэвэр дүн', report.balance),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (report.entries.isEmpty)
                        AppPanel(
                          child: ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.receipt_long_outlined),
                            title: const Text('Тайланд оруулах гүйлгээ алга.'),
                            subtitle: Text(
                              range == null
                                  ? 'Гүйлгээ хэсгээс орлого, зарлага нэмнэ үү.'
                                  : 'Өөр хугацаа сонгох эсвэл шүүлтийг арилгана уу.',
                            ),
                          ),
                        )
                      else
                        Text(
                          'Гүйлгээ (${report.entries.length})',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                    ],
                  ),
                ),
                SliverPadding(
                  padding: EdgeInsets.fromLTRB(padding, 0, padding, padding),
                  sliver: SliverList.builder(
                    itemCount: report.entries.length,
                    itemBuilder: (context, index) {
                      final entry = report.entries[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 8),
                        child: ListTile(
                          title: Text(
                            entry.title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          subtitle: Text(
                            '${formatReportDate(entry.date)} · ${entry.category}',
                          ),
                          trailing: Text(formatMoney(entry.amount, sign: true)),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _total(BuildContext context, String label, int amount) {
    return SizedBox(
      width: 155,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: Theme.of(context).textTheme.labelMedium),
          const SizedBox(height: 4),
          Text(
            formatMoney(amount),
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ],
      ),
    );
  }
}
