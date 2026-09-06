import 'package:flutter/material.dart';
import 'login_form.dart';
import 'register_page.dart';

/// 登录页面（独立页面）
class LoginPage extends StatelessWidget {
  const LoginPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('登录'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: LoginForm(
          onLoginSuccess: () {
            Navigator.of(context).pop(true);
          },
          onGoToRegister: () {
            Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const RegisterPage()),
            );
          },
        ),
      ),
    );
  }
}
