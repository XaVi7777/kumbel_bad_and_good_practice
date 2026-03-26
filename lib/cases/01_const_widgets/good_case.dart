import 'package:flutter/material.dart';

/// Кейс 1: Использование const конструкторов
///
/// Проблема в bad_case:
/// — Ни один виджет не объявлен как const.
/// — При каждом rebuild Flutter создаёт новые экземпляры виджетов,
///   даже если они не изменились.
/// — Это лишняя нагрузка на сборщик мусора и замедление отрисовки.
///
/// Правило: если виджет и все его параметры известны на этапе компиляции —
/// ставьте const. Анализатор подскажет, но лучше привыкнуть сразу.

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key}); // const конструктор + super.key

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        // const для виджетов со статическим содержимым
        title: const Text('Профиль'),
        actions: const [
          Icon(Icons.settings),
        ],
      ),
      body: const Column(
        children: [
          // const позволяет Flutter закешировать всё поддерево —
          // при rebuild оно не пересоздаётся
          Padding(
            padding: EdgeInsets.all(16.0), // EdgeInsets.all — уже const-friendly
            child: CircleAvatar(
              radius: 50,
              child: Icon(Icons.person, size: 50),
            ),
          ),
          Text(
            'Имя пользователя',
            style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
          ),
          SizedBox(height: 8), // const SizedBox дешевле, чем пустой Container
          Text(
            'email@example.com',
            style: TextStyle(fontSize: 16, color: Colors.grey),
          ),
          SizedBox(height: 24),
          Divider(),
          // Каждый ListTile со статическим содержимым тоже const
          ListTile(
            leading: Icon(Icons.email),
            title: Text('Написать'),
            trailing: Icon(Icons.arrow_forward_ios),
          ),
          ListTile(
            leading: Icon(Icons.phone),
            title: Text('Позвонить'),
            trailing: Icon(Icons.arrow_forward_ios),
          ),
          ListTile(
            leading: Icon(Icons.location_on),
            title: Text('На карте'),
            trailing: Icon(Icons.arrow_forward_ios),
          ),
        ],
      ),
    );
  }
}
