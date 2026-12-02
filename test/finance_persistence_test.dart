import 'package:biydaalt/finance_models.dart';
import 'package:biydaalt/finance_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  late SharedPreferences preferences;
  final entry = FinanceEntry(
    id: 'bank_test',
    title: 'Цалин',
    category: 'Орлого',
    amount: 100000,
    date: DateTime(2026, 12, 2),
    paymentMethod: 'Банк',
  );

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    preferences = await SharedPreferences.getInstance();
  });

  test('Local account transactions persist and stay isolated', () async {
    final store = FinanceStore.local(preferences, scope: 'account:first');
    expect(store.entries, isEmpty);
    store.saveEntry(entry);
    store.dispose();
    await preferences.reload();

    final reopened = FinanceStore.local(preferences, scope: 'account:first');
    final other = FinanceStore.local(preferences, scope: 'account:second');
    expect(reopened.entries.single.toJson(), entry.toJson());
    expect(other.entries, isEmpty);
    reopened.deleteEntry(entry.id);
    reopened.dispose();
    other.dispose();
    await preferences.reload();

    final afterDelete = FinanceStore.local(preferences, scope: 'account:first');
    expect(afterDelete.entries, isEmpty);
    afterDelete.dispose();
  });

  test('Import skips repeated records before and after reopening', () async {
    final store = FinanceStore.local(preferences);
    final originalCount = store.entries.length;
    expect(await store.importEntries([entry, entry]), 1);
    expect(await store.importEntries([entry]), 0);
    store.dispose();
    await preferences.reload();

    final reopened = FinanceStore.local(preferences);
    expect(await reopened.importEntries([entry]), 0);
    expect(reopened.entries, hasLength(originalCount + 1));
    reopened.dispose();
  });

  test('Local goal dates, priority and contributions persist', () async {
    final goal = SavingsGoal(
      id: 'trip',
      title: 'Аялал',
      target: 50000,
      saved: 5000,
      deadline: '2027 оны 1 сарын 12',
      deadlineDate: DateTime(2027, 1, 12),
      isPriority: true,
    );
    final store = FinanceStore.local(preferences, scope: 'account:first');
    store.addGoal(goal);
    store.addContribution(goal.id, 12000);
    store.dispose();
    await preferences.reload();

    final reopened = FinanceStore.local(preferences, scope: 'account:first');
    expect(reopened.goals.single.toJson(), goal.withSaved(17000).toJson());
    reopened.dispose();
  });
}
