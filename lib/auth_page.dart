import 'package:flutter/material.dart';

import 'app_colors.dart';

class AuthPage extends StatefulWidget {
  const AuthPage({
    super.key,
    required this.onLogin,
    required this.onSignUp,
    required this.onDemo,
    this.authAvailable = true,
    this.cloudEnabled = false,
  });

  final Future<String?> Function(String email, String password) onLogin;
  final Future<String?> Function(String name, String email, String password)
  onSignUp;
  final Future<void> Function() onDemo;
  final bool authAvailable;
  final bool cloudEnabled;

  @override
  State<AuthPage> createState() => _AuthPageState();
}

class _AuthPageState extends State<AuthPage> {
  final formKey = GlobalKey<FormState>();
  final name = TextEditingController();
  final email = TextEditingController();
  final password = TextEditingController();
  final confirm = TextEditingController();
  bool signUp = false;
  bool obscure = true;
  bool busy = false;
  String? error;

  @override
  void dispose() {
    name.dispose();
    email.dispose();
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> submit() async {
    if (busy || !formKey.currentState!.validate()) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = signUp
          ? await widget.onSignUp(
              name.text.trim(),
              email.text.trim().toLowerCase(),
              password.text,
            )
          : await widget.onLogin(
              email.text.trim().toLowerCase(),
              password.text,
            );
      if (mounted) setState(() => error = result);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = 'Бүртгэлийг хадгалж чадсангүй. Дахин оролдоно уу.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> openDemo() async {
    if (busy) return;
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await widget.onDemo();
    } catch (_) {
      if (mounted) {
        setState(() => error = 'Demo горимыг нээж чадсангүй.');
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void switchMode() {
    setState(() {
      signUp = !signUp;
      error = null;
      formKey.currentState?.reset();
      password.clear();
      confirm.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= 800;
    final form = Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (!wide) ...[
                  const CircleAvatar(
                    radius: 30,
                    backgroundColor: brand,
                    child: Text(
                      '₮',
                      style: TextStyle(color: Colors.white, fontSize: 29),
                    ),
                  ),
                  const SizedBox(height: 20),
                ],
                Text(
                  signUp ? 'Бүртгэл үүсгэх' : 'Тавтай морилно уу',
                  style: const TextStyle(
                    fontSize: 29,
                    fontWeight: FontWeight.bold,
                    color: ink,
                  ),
                ),
                const SizedBox(height: 7),
                Text(
                  signUp
                      ? 'Ухаалаг хэтэвчээ ашиглаж эхлээрэй.'
                      : 'Санхүүгээ нэг дороос удирдаарай.',
                  style: const TextStyle(color: Color(0xFF777385)),
                ),
                const SizedBox(height: 27),
                if (signUp) ...[
                  TextFormField(
                    controller: name,
                    key: const ValueKey('auth-name'),
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Нэр',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                    validator: (value) => (value?.trim().isEmpty ?? true)
                        ? 'Нэрээ оруулна уу'
                        : null,
                  ),
                  const SizedBox(height: 13),
                ],
                TextFormField(
                  controller: email,
                  key: const ValueKey('auth-email'),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(
                    labelText: 'Имэйл',
                    prefixIcon: Icon(Icons.mail_outline),
                  ),
                  validator: (value) =>
                      RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$')
                          .hasMatch(value?.trim() ?? '')
                      ? null
                      : 'Зөв имэйл оруулна уу',
                ),
                const SizedBox(height: 13),
                TextFormField(
                  controller: password,
                  key: const ValueKey('auth-password'),
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: 'Нууц үг',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      tooltip: obscure ? 'Нууц үг харах' : 'Нууц үг нуух',
                      onPressed: () => setState(() => obscure = !obscure),
                      icon: Icon(
                        obscure
                            ? Icons.visibility_outlined
                            : Icons.visibility_off_outlined,
                      ),
                    ),
                  ),
                  validator: (value) => (value?.length ?? 0) < 8
                      ? 'Дор хаяж 8 тэмдэгт оруулна уу'
                      : null,
                ),
                if (signUp) ...[
                  const SizedBox(height: 13),
                  TextFormField(
                    controller: confirm,
                    key: const ValueKey('auth-confirm'),
                    obscureText: obscure,
                    decoration: const InputDecoration(
                      labelText: 'Нууц үг давтах',
                      prefixIcon: Icon(Icons.verified_user_outlined),
                    ),
                    validator: (value) => value == password.text
                        ? null
                        : 'Нууц үг таарахгүй байна',
                  ),
                ],
                if (error != null) ...[
                  const SizedBox(height: 14),
                  Text(error!, style: const TextStyle(color: Colors.red)),
                ],
                const SizedBox(height: 22),
                FilledButton(
                  onPressed: busy || !widget.authAvailable ? null : submit,
                  style: FilledButton.styleFrom(
                    backgroundColor: brand,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                  ),
                  child: Text(
                    busy
                        ? 'Түр хүлээнэ үү…'
                        : (signUp ? 'Бүртгүүлэх' : 'Нэвтрэх'),
                  ),
                ),
                const SizedBox(height: 9),
                TextButton(
                  onPressed: busy || !widget.authAvailable ? null : switchMode,
                  child: Text(
                    signUp
                        ? 'Бүртгэлтэй юу? Нэвтрэх'
                        : 'Бүртгэлгүй юу? Бүртгүүлэх',
                  ),
                ),
                OutlinedButton(
                  onPressed: busy ? null : openDemo,
                  child: const Text('Demo байдлаар үзэх'),
                ),
                const SizedBox(height: 12),
                Text(
                  !widget.authAvailable
                      ? 'Бүртгэлийн үйлчилгээ нээгдсэнгүй. Demo горимоор үзэж болно.'
                      : widget.cloudEnabled
                      ? 'Бүртгэл болон гүйлгээ Firebase-д хадгалагдана.'
                      : 'Энэ горимд бүртгэл, гүйлгээ энэ төхөөрөмж дээр хадгалагдана.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.grey, fontSize: 11),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Scaffold(
      body: SafeArea(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (wide)
              Expanded(
                child: ColoredBox(
                  color: const Color(0xFF18132F),
                  child: const Center(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(48),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: brand,
                            child: Text(
                              '₮',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 34,
                              ),
                            ),
                          ),
                          SizedBox(height: 26),
                          Text(
                            'Ухаалаг хэтэвч',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 33,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          SizedBox(height: 12),
                          Text(
                            'Санхүүгээ ухаалгаар төлөвлөж, зорилгодоо ойртоорой.',
                            style: TextStyle(
                              color: Color(0xFFBEB8D1),
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            Expanded(child: SingleChildScrollView(child: form)),
          ],
        ),
      ),
    );
  }
}
