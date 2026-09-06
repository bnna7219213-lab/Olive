import 'package:flutter/material.dart';
import '../../utils/debug_overlay.dart';
import 'register_form.dart';
import 'login_page.dart';

/// 注册页面（独立页面）
class RegisterPage extends StatelessWidget {
  const RegisterPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('注册'),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: DebugFloatingEntry(
          child: RegisterForm(
            onRegisterSuccess: () {
              Navigator.of(context).pop(true);
            },
            onGoToLogin: () {
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const LoginPage()),
              );
            },
          ),
        ),
      ),
    );
  }
}
