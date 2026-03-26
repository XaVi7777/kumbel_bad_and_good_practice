import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class TodoScreen extends StatefulWidget {
  @override
  State<TodoScreen> createState() => _TodoScreenState();
}

class _TodoScreenState extends State<TodoScreen> {
  List<Map<String, dynamic>> todos = [];
  bool isLoading = false;

  @override
  void initState() {
    super.initState();
    _loadTodos();
  }

  Future<void> _loadTodos() async {
    setState(() => isLoading = true);

    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';

    final response = await http.get(
      Uri.parse('https://api.myapp.com/todos'),
      headers: {'Authorization': 'Bearer $token'},
    );

    final data = jsonDecode(response.body) as List;

    final filtered = data
        .where((t) => t['isCompleted'] == false)
        .toList()
      ..sort((a, b) => (b['priority'] as int).compareTo(a['priority'] as int));

    if (filtered.length > 10) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('У вас слишком много задач!')),
      );
    }

    setState(() {
      todos = List<Map<String, dynamic>>.from(filtered);
      isLoading = false;
    });
  }

  Future<void> _toggleTodo(int index) async {
    final todo = todos[index];
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString('token') ?? '';

    await http.patch(
      Uri.parse('https://api.myapp.com/todos/${todo['id']}'),
      headers: {
        'Authorization': 'Bearer $token',
        'Content-Type': 'application/json',
      },
      body: jsonEncode({'isCompleted': true}),
    );

    setState(() {
      todos.removeAt(index);
    });
  }

  Color _getPriorityColor(int priority) {
    if (priority >= 8) return Colors.red;
    if (priority >= 5) return Colors.orange;
    return Colors.green;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Задачи')),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : ListView.builder(
              itemCount: todos.length,
              itemBuilder: (context, index) {
                final todo = todos[index];
                return ListTile(
                  leading: CircleAvatar(
                    backgroundColor: _getPriorityColor(todo['priority']),
                    child: Text('${todo['priority']}'),
                  ),
                  title: Text(todo['title'] ?? ''),
                  subtitle: Text(todo['description'] ?? ''),
                  trailing: Checkbox(
                    value: false,
                    onChanged: (_) => _toggleTodo(index),
                  ),
                );
              },
            ),
    );
  }
}
