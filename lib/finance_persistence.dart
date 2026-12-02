import 'package:cloud_firestore/cloud_firestore.dart';

import 'finance_models.dart';

class FirestoreFinancePersistence {
  FirestoreFinancePersistence(this.firestore, String uid)
    : _user = firestore.collection('users').doc(uid);

  final FirebaseFirestore firestore;
  final DocumentReference<Map<String, dynamic>> _user;

  CollectionReference<Map<String, dynamic>> get _entries =>
      _user.collection('transactions');
  CollectionReference<Map<String, dynamic>> get _goals =>
      _user.collection('goals');

  Stream<List<FinanceEntry>> watchEntries() => _entries.snapshots().map(
    (snapshot) =>
        snapshot.docs
            .map((document) => FinanceEntry.fromJson(document.data()))
            .toList()
          ..sort((first, second) => second.date.compareTo(first.date)),
  );

  Stream<List<SavingsGoal>> watchGoals() => _goals.snapshots().map(
    (snapshot) => snapshot.docs
        .map((document) => SavingsGoal.fromJson(document.data()))
        .toList(),
  );

  Future<void> saveEntry(FinanceEntry entry) =>
      _entries.doc(entry.id).set(entry.toJson());

  Future<int> importEntries(List<FinanceEntry> entries) async {
    var imported = 0;
    for (var start = 0; start < entries.length; start += 450) {
      final chunk = entries.skip(start).take(450).toList();
      imported += await firestore.runTransaction((transaction) async {
        final missing = <FinanceEntry>[];
        for (final entry in chunk) {
          final snapshot = await transaction.get(_entries.doc(entry.id));
          if (!snapshot.exists) missing.add(entry);
        }
        for (final entry in missing) {
          transaction.set(_entries.doc(entry.id), entry.toJson());
        }
        return missing.length;
      });
    }
    return imported;
  }

  Future<void> deleteEntry(String id) => _entries.doc(id).delete();

  Future<void> saveGoal(SavingsGoal goal) =>
      _goals.doc(goal.id).set(goal.toJson());

  Future<void> addContribution(String id, int amount) async {
    final reference = _goals.doc(id);
    await firestore.runTransaction((transaction) async {
      final document = await transaction.get(reference);
      final data = document.data();
      if (data == null) return;
      final goal = SavingsGoal.fromJson(data);
      final contribution = amount.clamp(0, goal.remaining);
      if (contribution > 0) {
        transaction.update(reference, {'saved': goal.saved + contribution});
      }
    });
  }

  Future<void> deleteGoal(String id) => _goals.doc(id).delete();
}
