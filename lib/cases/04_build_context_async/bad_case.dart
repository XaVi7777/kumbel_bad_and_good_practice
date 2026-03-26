import 'package:flutter/material.dart';

class LoginScreen extends StatefulWidget {
  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final emailController = TextEditingController();
  final passwordController = TextEditingController();

  Future<void> _login() async {
    final email = emailController.text;
    final password = passwordController.text;

    await Future.delayed(Duration(seconds: 2));

    if (email == 'admin' && password == '1234') {
      Navigator.of(context).pushReplacementNamed('/home');
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Неверный логин или пароль')),
      );
    }
  }

  Future<void> _deleteAccount() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Удалить аккаунт?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text('Нет')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('Да')),
        ],
      ),
    );

    if (confirm == true) {
      await Future.delayed(Duration(seconds: 1));

      Navigator.of(context).pushReplacementNamed('/goodbye');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Вход')),
      body: Padding(
        padding: EdgeInsets.all(24),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            TextField(controller: emailController, decoration: InputDecoration(labelText: 'Email')),
            SizedBox(height: 16),
            TextField(controller: passwordController, obscureText: true, decoration: InputDecoration(labelText: 'Пароль')),
            SizedBox(height: 24),
            ElevatedButton(onPressed: _login, child: Text('Войти')),
            TextButton(onPressed: _deleteAccount, child: Text('Удалить аккаунт')),
          ],
        ),
      ),
    );
  }
}
