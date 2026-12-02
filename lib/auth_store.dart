import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DemoAccount {
  const DemoAccount({required this.name, required this.email, this.uid});
  final String name;
  final String email;
  final String? uid;
}

abstract interface class AccountStore {
  DemoAccount? get current;
  Future<String?> signUp(String name, String email, String password);
  Future<String?> login(String email, String password);
  Future<void> logout();
}

class AuthStore implements AccountStore {
  AuthStore(this.preferences);

  static const accountKey = 'demo_account';
  static const signedInKey = 'demo_signed_in';

  final SharedPreferences preferences;

  Map<String, dynamic>? get _record {
    final raw = preferences.get(accountKey);
    if (raw is! String) return null;
    try {
      final record = jsonDecode(raw);
      if (record is Map<String, dynamic> &&
          record['name'] is String &&
          record['email'] is String &&
          record['salt'] is String &&
          record['passwordHash'] is String) {
        return record;
      }
      return null;
    } on FormatException {
      return null;
    }
  }

  @override
  DemoAccount? get current {
    if (preferences.get(signedInKey) != true) return null;
    final record = _record;
    if (record == null) return null;
    return DemoAccount(
      name: record['name'] as String,
      email: record['email'] as String,
    );
  }

  @override
  Future<String?> signUp(String name, String email, String password) async {
    if (_record?['email'] == email) return 'Энэ имэйлээр бүртгэл үүссэн байна.';
    final random = Random.secure();
    final salt = base64UrlEncode(
      List<int>.generate(16, (_) => random.nextInt(256)),
    );
    final record = {
      'name': name,
      'email': email,
      'salt': salt,
      'passwordHash': _hash(salt, password),
    };
    await preferences.setString(accountKey, jsonEncode(record));
    await preferences.setBool(signedInKey, true);
    return null;
  }

  @override
  Future<String?> login(String email, String password) async {
    final record = _record;
    if (record == null ||
        record['email'] != email ||
        record['passwordHash'] != _hash(record['salt'] as String, password)) {
      return 'Имэйл эсвэл нууц үг буруу байна.';
    }
    await preferences.setBool(signedInKey, true);
    return null;
  }

  @override
  Future<void> logout() => preferences.setBool(signedInKey, false);

  String _hash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();
}
