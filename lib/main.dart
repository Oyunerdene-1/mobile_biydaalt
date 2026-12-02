import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'auth_page.dart';
import 'auth_store.dart';
import 'bank_import_page.dart';
import 'dashboard.dart';
import 'feature_pages.dart';
import 'finance_models.dart';
import 'finance_report_page.dart';
import 'finance_store.dart';
import 'firebase_auth_store.dart';
import 'firebase_options.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final options = DefaultFirebaseOptions.currentPlatform;
    final app = options == null
        ? null
        : await Firebase.initializeApp(options: options);
    runApp(MyApp(firebaseApp: app));
  } catch (_) {
    runApp(const MyApp(firebaseSetupError: true));
  }
}

const brand = Color(0xFF5D43C8);
const ink = Color(0xFF25213A);
const canvas = Color(0xFFF7F6FA);

class MyApp extends StatefulWidget {
  const MyApp({super.key, this.firebaseApp, this.firebaseSetupError = false});
  final FirebaseApp? firebaseApp;
  final bool firebaseSetupError;

  @override
  State<MyApp> createState() => _MyAppState();
}

class _MyAppState extends State<MyApp> {
  final messenger = GlobalKey<ScaffoldMessengerState>();
  AccountStore? authStore;
  SharedPreferences? preferences;
  bool loading = true;
  bool demo = false;
  bool signingOut = false;
  DemoAccount? current;

  @override
  void initState() {
    super.initState();
    loadAccount();
  }

  Future<void> loadAccount() async {
    try {
      preferences = await SharedPreferences.getInstance();
    } catch (_) {
      // Cloud accounts can sign in even if native preferences are unavailable.
    }
    try {
      final app = widget.firebaseApp;
      if (app != null) {
        final auth = FirebaseAuth.instanceFor(app: app);
        await auth.authStateChanges().first;
        authStore = FirebaseAuthStore(auth);
      } else if (!widget.firebaseSetupError && preferences != null) {
        authStore = AuthStore(preferences!);
      }
      current = authStore?.current;
    } catch (_) {
      authStore = null;
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<String?> login(String email, String password) async {
    final store = authStore;
    if (store == null) return 'Бүртгэлийн сан нээгдсэнгүй.';
    final error = await store.login(email, password);
    if (error == null && mounted) setState(() => current = store.current);
    return error;
  }

  Future<String?> signUp(String name, String email, String password) async {
    final store = authStore;
    if (store == null) return 'Бүртгэлийн сан нээгдсэнгүй.';
    final error = await store.signUp(name, email, password);
    if (error == null && mounted) setState(() => current = store.current);
    return error;
  }

  Future<void> logout() async {
    if (signingOut) return;
    signingOut = true;
    try {
      if (!demo) await authStore?.logout();
      if (mounted) {
        setState(() {
          demo = false;
          current = null;
        });
      }
    } catch (_) {
      messenger.currentState?.showSnackBar(
        const SnackBar(content: Text('Бүртгэлээс гарч чадсангүй.')),
      );
    } finally {
      signingOut = false;
    }
  }

  void openDemo() {
    setState(() {
      demo = true;
      current = const DemoAccount(
        name: 'Бат-Эрдэнэ',
        email: 'demo@example.com',
      );
    });
  }

  FinanceStore createFinanceStore(DemoAccount account) {
    final app = widget.firebaseApp;
    final uid = account.uid;
    if (!demo && app != null && uid != null) {
      return FinanceStore.cloud(FirebaseFirestore.instanceFor(app: app), uid);
    }
    final prefs = preferences;
    return prefs == null
        ? FinanceStore()
        : FinanceStore.local(
            prefs,
            scope: demo ? 'demo' : 'account:${account.email}',
          );
  }

  @override
  Widget build(BuildContext context) {
    final account = current;
    return MaterialApp(
      scaffoldMessengerKey: messenger,
      title: 'Ухаалаг хэтэвч',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: brand, primary: brand),
        scaffoldBackgroundColor: canvas,
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: const Color(0xFFF8F8FB),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        ),
      ),
      home: loading
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : account == null
          ? AuthPage(
              onLogin: login,
              onSignUp: signUp,
              onDemo: () async => openDemo(),
              authAvailable: authStore != null,
              cloudEnabled: widget.firebaseApp != null,
            )
          : FinanceShell(
              key: ValueKey(demo ? 'demo' : (account.uid ?? account.email)),
              name: account.name,
              email: account.email,
              onLogout: logout,
              dataMode: demo
                  ? DataMode.demo
                  : account.uid != null
                  ? DataMode.cloud
                  : DataMode.local,
              createStore: () => createFinanceStore(account),
            ),
    );
  }
}

enum DataMode {
  demo('Demo өгөгдөл'),
  local('Төхөөрөмжид хадгална'),
  cloud('Firebase');

  const DataMode(this.label);
  final String label;
}

class FinanceShell extends StatefulWidget {
  const FinanceShell({
    super.key,
    required this.name,
    required this.email,
    required this.onLogout,
    this.dataMode = DataMode.demo,
    this.createStore,
  });
  final String name;
  final String email;
  final VoidCallback onLogout;
  final DataMode dataMode;
  final FinanceStore Function()? createStore;
  @override
  State<FinanceShell> createState() => _FinanceShellState();
}

class _FinanceShellState extends State<FinanceShell> {
  late final FinanceStore store = widget.createStore?.call() ?? FinanceStore();
  int selected = 0;
  bool exitDialogOpen = false;
  static const destinations = [
    ('Нүүр', Icons.dashboard_outlined),
    ('Гүйлгээ', Icons.receipt_long_outlined),
    ('Төсөв', Icons.pie_chart_outline),
    ('Зорилго', Icons.track_changes_outlined),
    ('Тайлан', Icons.bar_chart_outlined),
    ('Профайл', Icons.person_outline),
    ('Банкны хуулга', Icons.upload_file_outlined),
  ];

  @override
  void dispose() {
    store.dispose();
    super.dispose();
  }

  void navigate(int index) => setState(() => selected = index);

  Future<void> confirmExit() async {
    if (exitDialogOpen) return;
    exitDialogOpen = true;
    final exit = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Аппаас гарах уу?'),
        content: const Text('Та аппыг хаах гэж байна.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Болих'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Гарах'),
          ),
        ],
      ),
    );
    exitDialogOpen = false;
    if (exit == true && mounted) {
      await SystemNavigator.pop();
    }
  }

  Future<void> addTransaction([FinanceEntry? existing]) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => TransactionEditor(store: store, existing: existing),
    );
  }

  Future<void> addGoal() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => GoalEditor(store: store),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isWide = MediaQuery.sizeOf(context).width >= 850;
    final page = AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        if (store.isLoading) {
          return const Center(child: CircularProgressIndicator());
        }
        final content = switch (selected) {
          0 => DashboardPage(
            store: store,
            userName: widget.name,
            isDemo: widget.dataMode == DataMode.demo,
            onAddTransaction: () => addTransaction(),
            onNavigate: navigate,
          ),
          1 => TransactionsPage(
            store: store,
            onAdd: () => addTransaction(),
            onEdit: addTransaction,
            onImport: () => navigate(6),
          ),
          2 => BudgetPage(store: store),
          3 => GoalsPage(store: store, onAdd: addGoal),
          4 => FinanceReportPage(store: store),
          5 => ProfilePage(
            name: widget.name,
            email: widget.email,
            onLogout: widget.onLogout,
            dataMode: widget.dataMode,
          ),
          _ => BankImportPage(store: store),
        };
        final error = store.persistenceError;
        return error == null
            ? content
            : Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.sync_problem),
                    title: Text(error),
                    trailing: store.canRetryLoading
                        ? TextButton(
                            onPressed: store.retryLoading,
                            child: const Text('Дахин оролдох'),
                          )
                        : null,
                  ),
                  Expanded(child: content),
                ],
              );
      },
    );
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) confirmExit();
      },
      child: Scaffold(
        appBar: isWide
            ? null
            : AppBar(
                backgroundColor: Colors.white,
                surfaceTintColor: Colors.white,
                elevation: 0,
                toolbarHeight: 58,
                leading: Builder(
                  builder: (context) => IconButton(
                    tooltip: 'Цэс нээх',
                    icon: const Icon(Icons.menu, color: ink),
                    onPressed: () => Scaffold.of(context).openDrawer(),
                  ),
                ),
                title: const Text(
                  'Ухаалаг хэтэвч',
                  style: TextStyle(
                    color: ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                actions: [
                  IconButton(
                    tooltip: 'Мэдэгдэл',
                    icon: const Icon(Icons.notifications_none, color: ink),
                    onPressed: _showNotifications,
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 4, right: 16),
                    child: IconButton(
                      tooltip: 'Профайл',
                      onPressed: () => navigate(5),
                      icon: CircleAvatar(
                        radius: 16,
                        backgroundColor: Color(0xFF3D2D74),
                        child: Text(
                          widget.name.isEmpty ? '?' : widget.name[0],
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
        drawer: isWide ? null : _mobileDrawer(),
        body: SafeArea(
          child: Row(
            children: [
              if (isWide) _sidebar(),
              Expanded(
                child: Column(
                  children: [
                    if (isWide) _topbar(),
                    Expanded(child: page),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: isWide
            ? null
            : NavigationBar(
                height: 68,
                backgroundColor: Colors.white,
                indicatorColor: const Color(0xFFEDE9FF),
                selectedIndex: switch (selected) {
                  3 => 2,
                  4 => 3,
                  5 => 4,
                  2 => 0,
                  6 => 1,
                  _ => selected,
                },
                onDestinationSelected: (index) =>
                    navigate([0, 1, 3, 4, 5][index]),
                destinations: const [
                  NavigationDestination(
                    icon: Icon(Icons.home_outlined),
                    selectedIcon: Icon(Icons.home),
                    label: 'Нүүр',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.receipt_long_outlined),
                    selectedIcon: Icon(Icons.receipt_long),
                    label: 'Гүйлгээ',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.track_changes_outlined),
                    selectedIcon: Icon(Icons.track_changes),
                    label: 'Зорилго',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.bar_chart_outlined),
                    selectedIcon: Icon(Icons.bar_chart),
                    label: 'Тайлан',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: 'Профайл',
                  ),
                ],
              ),
      ),
    );
  }

  void _showNotifications() {
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Мэдэгдэл'),
        content: const Text(
          'Одоогоор шинэ мэдэгдэл алга. Төсвийн явцыг цэснээс харж болно.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Хаах'),
          ),
        ],
      ),
    );
  }

  Widget _mobileDrawer() => Drawer(
    backgroundColor: const Color(0xFF18132F),
    child: SafeArea(
      child: _scrollableNavigation([
        const Padding(
          padding: EdgeInsets.fromLTRB(22, 28, 20, 28),
          child: Row(
            children: [
              CircleAvatar(
                backgroundColor: brand,
                child: Text(
                  '₮',
                  style: TextStyle(color: Colors.white, fontSize: 22),
                ),
              ),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Ухаалаг хэтэвч',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                      ),
                    ),
                    Text(
                      'Санхүүгээ ухаалгаар',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(color: Color(0xFFAAA5BB), fontSize: 11),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        ...List.generate(destinations.length, (index) {
          final item = destinations[index];
          final active = selected == index;
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
            child: ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(11),
              ),
              tileColor: active ? brand : Colors.transparent,
              leading: Icon(
                item.$2,
                color: active ? Colors.white : const Color(0xFFAAA5BB),
              ),
              title: Text(
                item.$1,
                style: TextStyle(
                  color: active ? Colors.white : const Color(0xFFAAA5BB),
                ),
              ),
              onTap: () {
                Navigator.pop(context);
                navigate(index);
              },
            ),
          );
        }),
        Padding(
          padding: const EdgeInsets.all(22),
          child: Text(
            widget.dataMode.label,
            style: const TextStyle(color: Color(0xFF8BD0A6), fontSize: 11),
          ),
        ),
      ]),
    ),
  );

  Widget _sidebar() => Container(
    width: 254,
    color: const Color(0xFF18132F),
    padding: const EdgeInsets.fromLTRB(18, 26, 18, 20),
    child: _scrollableNavigation([
      Row(
        children: [
          Container(
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: brand,
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Text(
              '₮',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 23,
              ),
            ),
          ),
          const SizedBox(width: 12),
          const Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Ухаалаг хэтэвч',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 17,
                  ),
                ),
                Text(
                  'Санхүүгээ ухаалгаар',
                  style: TextStyle(color: Color(0xFFAAA5BB), fontSize: 11),
                ),
              ],
            ),
          ),
        ],
      ),
      const SizedBox(height: 38),
      const Text(
        'ҮНДСЭН ЦЭС',
        style: TextStyle(
          color: Color(0xFF817B98),
          fontSize: 11,
          letterSpacing: 1.5,
        ),
      ),
      const SizedBox(height: 12),
      ...List.generate(destinations.length, (index) {
        final item = destinations[index];
        final active = selected == index;
        return Padding(
          padding: const EdgeInsets.only(bottom: 4),
          child: Material(
            color: active ? brand : Colors.transparent,
            borderRadius: BorderRadius.circular(11),
            child: InkWell(
              borderRadius: BorderRadius.circular(11),
              onTap: () => navigate(index),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 13,
                ),
                child: Row(
                  children: [
                    Icon(
                      item.$2,
                      color: active ? Colors.white : const Color(0xFFAAA5BB),
                      size: 20,
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Text(
                        item.$1,
                        style: TextStyle(
                          color: active
                              ? Colors.white
                              : const Color(0xFFAAA5BB),
                          fontWeight: active
                              ? FontWeight.w600
                              : FontWeight.normal,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      }),
      const SizedBox(height: 16),
      Container(
        width: double.infinity,
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: const Color(0xFF241E40),
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(Icons.auto_awesome, color: Color(0xFFA996FF)),
            SizedBox(height: 12),
            Text(
              '7 хоногийн цуврал',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 5),
            Text(
              'Өнөөдөр гүйлгээгээ бүртгээрэй',
              style: TextStyle(color: Color(0xFFAAA5BB), fontSize: 11),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      Text(
        widget.dataMode.label,
        style: const TextStyle(color: Color(0xFF8BD0A6), fontSize: 11),
      ),
    ]),
  );

  Widget _scrollableNavigation(List<Widget> children) =>
      ListView(primary: false, padding: EdgeInsets.zero, children: children);

  Widget _topbar() => Container(
    height: 70,
    padding: const EdgeInsets.symmetric(horizontal: 32),
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(bottom: BorderSide(color: Color(0xFFEDEBF1))),
    ),
    child: Row(
      children: [
        Icon(Icons.search, color: Colors.grey),
        SizedBox(width: 10),
        const Expanded(
          flex: 2,
          child: Text(
            'Гүйлгээ, зорилгоо хянах...',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(color: Colors.grey),
          ),
        ),
        Text(
          widget.dataMode.label,
          style: const TextStyle(color: Color(0xFF52B58A), fontSize: 12),
        ),
        SizedBox(width: 22),
        CircleAvatar(
          backgroundColor: Color(0xFF3D2D74),
          child: Text(
            widget.name.isEmpty ? '?' : widget.name[0],
            style: const TextStyle(color: Colors.white),
          ),
        ),
        SizedBox(width: 9),
        Flexible(
          child: Text(
            widget.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}
