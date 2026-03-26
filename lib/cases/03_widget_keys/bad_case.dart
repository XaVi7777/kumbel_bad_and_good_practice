import 'package:flutter/material.dart';

class TaskListScreen extends StatefulWidget {
  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  List<String> tasks = ['Купить молоко', 'Позвонить маме', 'Сделать ДЗ', 'Почитать книгу'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Мои задачи')),
      body: ListView.builder(
        itemCount: tasks.length,
        itemBuilder: (context, index) {
          return Dismissible(
            key: ValueKey(index),
            onDismissed: (direction) {
              setState(() {
                tasks.removeAt(index);
              });
            },
            child: TaskTile(title: tasks[index]),
          );
        },
      ),
    );
  }
}

class TaskTile extends StatefulWidget {
  final String title;
  TaskTile({required this.title});

  @override
  State<TaskTile> createState() => _TaskTileState();
}

class _TaskTileState extends State<TaskTile> {
  bool isDone = false;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      title: Text(
        widget.title,
        style: TextStyle(
          decoration: isDone ? TextDecoration.lineThrough : null,
        ),
      ),
      value: isDone,
      onChanged: (value) => setState(() => isDone = value ?? false),
    );
  }
}
