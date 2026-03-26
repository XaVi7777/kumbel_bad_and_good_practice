import 'package:flutter/material.dart';

/// Кейс 4: Безопасное использование BuildContext после async-операций
///
/// Проблема в bad_case:
/// — После await используется context без проверки mounted.
/// — Если пользователь закрыл экран во время запроса, виджет
///   размонтирован, а context уже невалиден.
/// — Результат: краш приложения или «призрачные» SnackBar/Navigator.
///
/// Правило: после каждого await проверяйте `mounted` перед
/// использованием context. Это единственный надёжный способ
/// убедиться, что State ещё жив.

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  Future<void> _login() async {
    final email = emailController.text;
    final password = passwordController.text;

    await Future.delayed(const Duration(seconds: 2));

    // Проверяем mounted ПЕРЕД использованием context.
    // Если виджет размонтирован — просто выходим, ничего не делаем.
    if (!mounted) return;

    if (email == 'admin' && password == '1234') {
      Navigator.of(context).pushReplacementNamed('/home');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Неверный логин или пароль')),
      );
    }
  }

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Удалить аккаунт?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Нет')),
          TextButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Да')),
        ],
      ),
    );

    if (confirm != true) return;

    await Future.delayed(const Duration(seconds: 1));

    // После КАЖДОГО await — снова проверяем mounted.
    // Между двумя await пользователь мог закрыть экран.
    if (!mounted) return;

    Navigator.of(context).pushReplacementNamed('/goodbye');
  }

  @override
  void dispose() {
    // Не забываем освобождать контроллеры — иначе утечка памяти
    emailController.dispose();
    passwordController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Вход')),
      body: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(
                controller: emailController,
                decoration: const InputDecoration(labelText: 'Email')),
            const SizedBox(height: 16),
            TextField(
                controller: passwordController,
                obscureText: true,
                decoration: const InputDecoration(labelText: 'Пароль')),
            const SizedBox(height: 24),
            ElevatedButton(
                onPressed: _login, child: const Text('Войти')),
            TextButton(
                onPressed: _deleteAccount,
                child: const Text('Удалить аккаунт')),
          ],
        ),
      ),
    );
  }
}
