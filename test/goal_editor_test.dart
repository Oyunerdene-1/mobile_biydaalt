import 'package:biydaalt/feature_pages.dart';
import 'package:biydaalt/finance_store.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Goal contributions validate amounts and close cleanly', (
    tester,
  ) async {
    final store = FinanceStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GoalsPage(store: store, onAdd: () {}),
        ),
      ),
    );

    final addContribution = find.text('Хуримтлал нэмэх');
    await tester.ensureVisible(addContribution);
    await tester.pumpAndSettle();
    await tester.tap(addContribution);
    await tester.pumpAndSettle();

    final amount = find.byType(TextFormField);
    await tester.enterText(amount, '0');
    await tester.tap(find.text('Нэмэх'));
    await tester.pumpAndSettle();
    expect(find.text('0-ээс их бүхэл дүн оруулна уу'), findsOneWidget);

    await tester.enterText(amount, '1000');
    await tester.tap(find.text('Нэмэх'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(store.goals.first.saved, 901000);
    expect(tester.takeException(), isNull);
  });

  testWidgets('New goals reject invalid starting savings', (tester) async {
    final store = FinanceStore();
    addTearDown(store.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: GoalEditor(store: store)),
      ),
    );

    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Аялал');
    await tester.enterText(fields.at(1), '1000');
    await tester.enterText(fields.at(2), '1.5');
    final create = find.text('Зорилго үүсгэх');
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('0 эсвэл эерэг бүхэл дүн оруулна уу'), findsOneWidget);
    expect(store.goals.length, 3);

    await tester.enterText(fields.at(2), '1001');
    await tester.ensureVisible(create);
    await tester.pumpAndSettle();
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(find.text('Дүн зорилтот дүнгээс их байна'), findsOneWidget);
    expect(store.goals.length, 3);
  });

  test('Demo monthly savings use the displayed deadline', () {
    final store = FinanceStore();
    addTearDown(store.dispose);
    expect(store.goals.first.monthlyNeeded(DateTime(2026, 1)), 1050000);
  });

  test('Large contributions are capped before adding to savings', () {
    final store = FinanceStore();
    addTearDown(store.dispose);
    final goal = store.goals.first;
    final amount = int.tryParse('9223372036854775807') ?? 0x1fffffffffffff;
    store.addContribution(goal.id, amount);
    expect(store.goals.first.saved, goal.target);
  });
}
