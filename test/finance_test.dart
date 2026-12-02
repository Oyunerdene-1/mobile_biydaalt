import 'package:biydaalt/auth_store.dart';
import 'package:biydaalt/finance_models.dart';
import 'package:biydaalt/finance_store.dart';
import 'package:biydaalt/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  Future<void> openDemo(WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Demo байдлаар үзэх'));
    await tester.pumpAndSettle();
  }

  testWidgets('System back asks before closing the app', (tester) async {
    await openDemo(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Аппаас гарах уу?'), findsOneWidget);
    expect(find.text('Гарах'), findsOneWidget);
    await tester.tap(find.text('Болих'));
    await tester.pumpAndSettle();
    expect(find.text('Өглөөний мэнд, Бат-Эрдэнэ'), findsOneWidget);
  });

  testWidgets('Sign up, log out, and log back in', (tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Бүртгэлгүй юу? Бүртгүүлэх'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const ValueKey('auth-name')), 'Саруул');
    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'saruul@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      'password123',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-confirm')),
      'password123',
    );
    await tester.tap(find.text('Бүртгүүлэх').last);
    await tester.pumpAndSettle();
    expect(find.text('Өглөөний мэнд, Саруул'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('Өглөөний мэнд, Саруул'), findsOneWidget);
    await tester.tap(find.byTooltip('Профайл').first);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Гарах'));
    await tester.tap(find.text('Гарах'));
    await tester.pumpAndSettle();
    expect(find.text('Тавтай морилно уу'), findsOneWidget);
    await tester.enterText(
      find.byKey(const ValueKey('auth-email')),
      'saruul@example.com',
    );
    await tester.enterText(
      find.byKey(const ValueKey('auth-password')),
      'password123',
    );
    await tester.tap(find.text('Нэвтрэх').last);
    await tester.pumpAndSettle();
    expect(find.text('Өглөөний мэнд, Саруул'), findsOneWidget);
  });

  testWidgets('Transactions open bank import and navigation opens reports', (
    tester,
  ) async {
    await openDemo(tester);
    await tester.tap(find.text('Гүйлгээ').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Хуулга импортлох'));
    await tester.pumpAndSettle();
    expect(find.text('CSV файл сонгох'), findsOneWidget);
    await tester.tap(find.text('Хуулгаа хэрхэн бэлдэх вэ?'));
    await tester.pumpAndSettle();
    expect(find.text('CSV загвар татах'), findsOneWidget);
    await tester.tap(find.text('Тайлан').last);
    await tester.pumpAndSettle();
    expect(find.text('CSV татах'), findsOneWidget);
  });

  test('Monthly goal amount uses remaining balance and deadline', () {
    final goal = SavingsGoal(
      id: 'goal',
      title: 'Аялал',
      target: 1000,
      saved: 250,
      deadline: '2027 оны 4 сар',
      deadlineDate: DateTime(2027, 4),
      isPriority: true,
    );
    expect(goal.monthlyNeeded(DateTime(2027, 1)), 250);
    expect(goal.withSaved(400).monthlyNeeded(DateTime(2027, 1)), 200);
    expect(goal.withSaved(400).isPriority, isTrue);
  });

  test('MNT formatting and totals use whole numbers', () {
    expect(formatMoney(1250000), '1,250,000 ₮');
    expect(formatMoney(-186400), '−186,400 ₮');
    final store = FinanceStore();
    expect(store.income, 3850000);
    expect(store.expenses, 267100);
    expect(store.balance, 3582900);
    store.saveEntry(
      FinanceEntry(
        id: 'new',
        title: 'Шинэ зарлага',
        category: 'Хүнс',
        amount: -10000,
        date: DateTime(2025, 6, 15),
      ),
    );
    expect(store.expenses, 277100);
    store.deleteEntry('new');
    expect(store.expenses, 267100);
  });

  testWidgets('Home renders and bottom navigation opens transactions', (
    tester,
  ) async {
    await openDemo(tester);
    expect(find.text('Өглөөний мэнд, Бат-Эрдэнэ'), findsOneWidget);
    expect(find.text('3,582,900 ₮'), findsWidgets);
    await tester.tap(find.byIcon(Icons.receipt_long_outlined).last);
    await tester.pumpAndSettle();
    expect(find.text('Орлого, зарлагаа нэг дороос хянаарай.'), findsOneWidget);
  });

  testWidgets('Mobile app bar opens menu, notifications, and profile', (
    tester,
  ) async {
    await openDemo(tester);
    expect(find.byTooltip('Цэс нээх'), findsOneWidget);
    expect(find.byTooltip('Мэдэгдэл'), findsOneWidget);
    expect(find.byTooltip('Профайл'), findsWidgets);

    await tester.tap(find.byTooltip('Цэс нээх'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Төсөв').last);
    await tester.pumpAndSettle();
    expect(find.text('Ангилал бүрийн зарцуулалтаа хянаарай.'), findsOneWidget);

    await tester.tap(find.byTooltip('Мэдэгдэл'));
    await tester.pumpAndSettle();
    expect(
      find.text(
        'Одоогоор шинэ мэдэгдэл алга. Төсвийн явцыг цэснээс харж болно.',
      ),
      findsOneWidget,
    );
    await tester.tap(find.text('Хаах'));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Профайл').first);
    await tester.pumpAndSettle();
    expect(find.text('Demo орчны мэдээлэл'), findsOneWidget);
  });

  testWidgets('Drawer items stay reachable in a short viewport', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(760, 320);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      const MaterialApp(
        home: FinanceShell(
          name: 'Саруул',
          email: 'test@example.com',
          onLogout: _logout,
        ),
      ),
    );
    await tester.tap(find.byTooltip('Цэс нээх'));
    await tester.pumpAndSettle();
    final profile = find.descendant(
      of: find.byType(Drawer),
      matching: find.text('Профайл'),
    );
    await tester.scrollUntilVisible(
      profile,
      120,
      scrollable: find.descendant(
        of: find.byType(Drawer),
        matching: find.byType(Scrollable),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(profile);
    await tester.pumpAndSettle();
    expect(find.text('Demo орчны мэдээлэл'), findsOneWidget);
  });

  testWidgets('Wide layout handles a short viewport and a long name', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(900, 230);
    addTearDown(tester.view.reset);
    final name = List.filled(20, 'Саруул').join(' ');
    SharedPreferences.setMockInitialValues({
      AuthStore.signedInKey: true,
      AuthStore.accountKey: '{"name": 123}',
    });
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.text('Тавтай морилно уу'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: FinanceShell(
          name: name,
          email: 'test@example.com',
          onLogout: _logout,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text(name), findsOneWidget);
  });
}

void _logout() {}
