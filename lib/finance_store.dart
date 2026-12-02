import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart' show FirebaseFirestore;
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'finance_models.dart';
import 'finance_persistence.dart';

class FinanceStore extends ChangeNotifier {
  FinanceStore() : _entries = _sampleEntries(), _goals = _sampleGoals();

  FinanceStore.local(SharedPreferences preferences, {String scope = 'demo'})
    : _preferences = preferences,
      _localKey = 'finance.v1.$scope',
      _entries = scope == 'demo' ? _sampleEntries() : [],
      _goals = scope == 'demo' ? _sampleGoals() : [] {
    try {
      final raw = preferences.getString(_localKey!);
      if (raw == null) return;
      final data = jsonDecode(raw) as Map<String, dynamic>;
      final entries = (data['entries'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(FinanceEntry.fromJson)
          .toList();
      final goals = (data['goals'] as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(SavingsGoal.fromJson)
          .toList();
      _entries = entries;
      _goals = goals;
    } catch (_) {
      _entriesReadError = 'Төхөөрөмжид хадгалсан өгөгдлийг уншиж чадсангүй.';
    }
  }

  FinanceStore.cloud(FirebaseFirestore firestore, String uid)
    : _cloud = FirestoreFinancePersistence(firestore, uid),
      _entries = [],
      _goals = [] {
    retryLoading();
  }

  SharedPreferences? _preferences;
  String? _localKey;
  FirestoreFinancePersistence? _cloud;
  StreamSubscription<List<FinanceEntry>>? _entryUpdates;
  StreamSubscription<List<SavingsGoal>>? _goalUpdates;
  final Set<String> _pendingImportIds = {};
  int _localWriteId = 0;
  bool _disposed = false;
  bool _entriesLoading = false;
  bool _goalsLoading = false;
  String? _entriesReadError;
  String? _goalsReadError;
  String? _writeError;

  List<FinanceEntry> _entries;
  List<SavingsGoal> _goals;

  bool get isLoading => _entriesLoading || _goalsLoading;
  bool get canRetryLoading => _cloud != null || _writeError != null;
  String? get persistenceError =>
      _entriesReadError ?? _goalsReadError ?? _writeError;

  void retryLoading() {
    if (_disposed) return;
    final cloud = _cloud;
    if (cloud == null) {
      if (_writeError != null) unawaited(_saveLocalAndNotify());
      return;
    }
    unawaited(_entryUpdates?.cancel());
    unawaited(_goalUpdates?.cancel());
    _entriesLoading = _goalsLoading = true;
    _entriesReadError = _goalsReadError = _writeError = null;
    _entryUpdates = cloud.watchEntries().listen(
      (entries) {
        _entries = entries;
        _entriesLoading = false;
        _entriesReadError = null;
        notifyListeners();
      },
      onError: (Object error) {
        _entriesLoading = false;
        _entriesReadError = 'Firebase-ээс гүйлгээг уншиж чадсангүй.';
        notifyListeners();
      },
    );
    _goalUpdates = cloud.watchGoals().listen(
      (goals) {
        _goals = goals;
        _goalsLoading = false;
        _goalsReadError = null;
        notifyListeners();
      },
      onError: (Object error) {
        _goalsLoading = false;
        _goalsReadError = 'Firebase-ээс зорилгыг уншиж чадсангүй.';
        notifyListeners();
      },
    );
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    unawaited(_entryUpdates?.cancel());
    unawaited(_goalUpdates?.cancel());
    super.dispose();
  }

  static List<FinanceEntry> _sampleEntries() => [
    FinanceEntry(
      id: '1',
      title: 'Цалин',
      category: 'Орлого',
      amount: 3200000,
      date: DateTime(2025, 6, 14),
      paymentMethod: 'Хаан банк',
    ),
    FinanceEntry(
      id: '2',
      title: 'Номин супермаркет',
      category: 'Хүнс',
      amount: -186400,
      date: DateTime(2025, 6, 13),
    ),
    FinanceEntry(
      id: '3',
      title: 'UBCab',
      category: 'Тээвэр',
      amount: -18400,
      date: DateTime(2025, 6, 12),
      paymentMethod: 'QPay',
    ),
    FinanceEntry(
      id: '4',
      title: 'Unitel',
      category: 'Төлбөр',
      amount: -45500,
      date: DateTime(2025, 6, 11),
      paymentMethod: 'Автомат',
    ),
    FinanceEntry(
      id: '5',
      title: 'Coffee Fellows',
      category: 'Хүнс',
      amount: -16800,
      date: DateTime(2025, 6, 10),
    ),
    FinanceEntry(
      id: '6',
      title: 'Фриланс төсөл',
      category: 'Нэмэлт орлого',
      amount: 650000,
      date: DateTime(2025, 6, 8),
      paymentMethod: 'Шилжүүлэг',
    ),
  ];

  static List<SavingsGoal> _sampleGoals() => [
    SavingsGoal(
      id: '1',
      title: 'Япон руу аялах',
      target: 3000000,
      saved: 900000,
      deadline: '2026 оны 3 сар',
      deadlineDate: DateTime(2026, 3, 31),
      emoji: '✈️',
    ),
    SavingsGoal(
      id: '2',
      title: 'Гэнэтийн сан',
      target: 5000000,
      saved: 2400000,
      deadline: '2026 оны 6 сар',
      deadlineDate: DateTime(2026, 6, 30),
      emoji: '🛟',
    ),
    SavingsGoal(
      id: '3',
      title: 'Шинэ компьютер',
      target: 3600000,
      saved: 1800000,
      deadline: '2026 оны 12 сар',
      deadlineDate: DateTime(2026, 12, 31),
      emoji: '💻',
    ),
  ];

  List<FinanceEntry> get entries => List.unmodifiable(_entries);
  List<SavingsGoal> get goals => List.unmodifiable(_goals);
  int get income =>
      _entries.where((e) => e.isIncome).fold(0, (sum, e) => sum + e.amount);
  int get expenses =>
      _entries.where((e) => !e.isIncome).fold(0, (sum, e) => sum - e.amount);
  int get balance => income - expenses;
  int get savingsRate =>
      income == 0 ? 0 : ((balance / income) * 100).round().clamp(0, 100);

  int spentIn(String category) => _entries
      .where((e) => !e.isIncome && e.category == category)
      .fold(0, (sum, e) => sum - e.amount);

  Map<String, int> get expenseCategories {
    final result = <String, int>{};
    for (final entry in _entries.where((e) => !e.isIncome)) {
      result.update(
        entry.category,
        (value) => value - entry.amount,
        ifAbsent: () => -entry.amount,
      );
    }
    return result;
  }

  void saveEntry(FinanceEntry entry) {
    final cloud = _cloud;
    if (cloud != null) {
      unawaited(_writeCloud(() => cloud.saveEntry(entry)));
      return;
    }
    final index = _entries.indexWhere((item) => item.id == entry.id);
    if (index == -1) {
      _entries.insert(0, entry);
    } else {
      _entries[index] = entry;
    }
    unawaited(_saveLocalAndNotify());
  }

  Future<int> importEntries(Iterable<FinanceEntry> entries) async {
    final knownIds = {
      ..._entries.map((entry) => entry.id),
      ..._pendingImportIds,
    };
    final imported = entries.where((entry) => knownIds.add(entry.id)).toList();
    if (imported.isEmpty) return 0;
    final cloud = _cloud;
    if (cloud != null) {
      final ids = imported.map((entry) => entry.id).toSet();
      _pendingImportIds.addAll(ids);
      try {
        var count = 0;
        if (!await _writeCloud(() async {
          count = await cloud.importEntries(imported);
        })) {
          throw StateError('Firebase-д хуулгыг хадгалж чадсангүй.');
        }
        return count;
      } finally {
        _pendingImportIds.removeAll(ids);
      }
    } else {
      final revision = _localWriteId + 1;
      _entries.insertAll(0, imported);
      if (!await _saveLocalAndNotify()) {
        if (_localWriteId <= revision) {
          final failedEntries = imported.toSet();
          _entries.removeWhere(failedEntries.contains);
          if (!_disposed) notifyListeners();
        }
        throw StateError('Хуулгыг төхөөрөмжид хадгалж чадсангүй.');
      }
    }
    return imported.length;
  }

  void deleteEntry(String id) {
    final cloud = _cloud;
    if (cloud != null) {
      unawaited(_writeCloud(() => cloud.deleteEntry(id)));
      return;
    }
    _entries.removeWhere((entry) => entry.id == id);
    unawaited(_saveLocalAndNotify());
  }

  void addGoal(SavingsGoal goal) {
    final cloud = _cloud;
    if (cloud != null) {
      unawaited(_writeCloud(() => cloud.saveGoal(goal)));
      return;
    }
    _goals.add(goal);
    unawaited(_saveLocalAndNotify());
  }

  void addContribution(String id, int amount) {
    if (amount <= 0) return;
    final cloud = _cloud;
    if (cloud != null) {
      unawaited(_writeCloud(() => cloud.addContribution(id, amount)));
      return;
    }
    final index = _goals.indexWhere((goal) => goal.id == id);
    if (index < 0) return;
    final goal = _goals[index];
    final contribution = amount.clamp(0, goal.remaining);
    _goals[index] = goal.withSaved(goal.saved + contribution);
    unawaited(_saveLocalAndNotify());
  }

  void deleteGoal(String id) {
    final cloud = _cloud;
    if (cloud != null) {
      unawaited(_writeCloud(() => cloud.deleteGoal(id)));
      return;
    }
    _goals.removeWhere((goal) => goal.id == id);
    unawaited(_saveLocalAndNotify());
  }

  Future<bool> _saveLocalAndNotify() async {
    final preferences = _preferences;
    if (preferences == null || _entriesReadError != null) {
      notifyListeners();
      return _entriesReadError == null;
    }
    final revision = ++_localWriteId;
    final data = jsonEncode({'entries': _entries, 'goals': _goals});
    final write = _saveLocal(preferences, data, revision);
    notifyListeners();
    return write;
  }

  Future<bool> _saveLocal(
    SharedPreferences preferences,
    String data,
    int revision,
  ) async {
    String? error;
    try {
      if (!await preferences.setString(_localKey!, data)) {
        error = 'Өөрчлөлтийг төхөөрөмжид хадгалж чадсангүй.';
      }
    } catch (_) {
      error = 'Өөрчлөлтийг төхөөрөмжид хадгалж чадсангүй.';
    }
    if (!_disposed && revision == _localWriteId && error != _writeError) {
      _writeError = error;
      notifyListeners();
    }
    return error == null;
  }

  Future<bool> _writeCloud(Future<void> Function() write) async {
    try {
      await write();
      return true;
    } catch (_) {
      if (!_disposed) {
        _writeError = 'Firebase-д хадгалж чадсангүй. Дахин оролдоно уу.';
        notifyListeners();
      }
      return false;
    }
  }
}
