import 'package:firebase_auth/firebase_auth.dart';

import 'auth_store.dart';

class FirebaseAuthStore implements AccountStore {
  FirebaseAuthStore(this.auth);

  final FirebaseAuth auth;

  @override
  DemoAccount? get current {
    final user = auth.currentUser;
    final email = user?.email;
    if (user == null || email == null) return null;
    final name = user.displayName;
    return DemoAccount(
      name: name == null || name.isEmpty ? email.split('@').first : name,
      email: email,
      uid: user.uid,
    );
  }

  @override
  Future<String?> signUp(String name, String email, String password) async {
    final User? user;
    try {
      final result = await auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
      user = result.user;
    } on FirebaseAuthException catch (error) {
      return _message(error);
    }
    if (user == null) return 'Бүртгэл үүсгэж чадсангүй.';
    try {
      await user.updateDisplayName(name);
    } on FirebaseAuthException {
      // The account was created. Fall back to the email prefix for the name.
    }
    return null;
  }

  @override
  Future<String?> login(String email, String password) async {
    try {
      await auth.signInWithEmailAndPassword(email: email, password: password);
      return null;
    } on FirebaseAuthException catch (error) {
      return _message(error);
    }
  }

  @override
  Future<void> logout() => auth.signOut();

  String _message(FirebaseAuthException error) => switch (error.code) {
    'email-already-in-use' => 'Энэ имэйлээр бүртгэл үүссэн байна.',
    'invalid-email' => 'Зөв имэйл оруулна уу.',
    'weak-password' => 'Илүү найдвартай нууц үг оруулна уу.',
    'invalid-credential' ||
    'wrong-password' ||
    'user-not-found' => 'Имэйл эсвэл нууц үг буруу байна.',
    'user-disabled' => 'Энэ бүртгэлийг идэвхгүй болгосон байна.',
    'network-request-failed' => 'Интернет холболтоо шалгаад дахин оролдоно уу.',
    'too-many-requests' => 'Түр хүлээгээд дахин оролдоно уу.',
    'operation-not-allowed' => 'Firebase-д имэйл нэвтрэлтийг идэвхжүүлнэ үү.',
    _ => 'Бүртгэлийн үйлдэл амжилтгүй боллоо. Дахин оролдоно уу.',
  };
}
