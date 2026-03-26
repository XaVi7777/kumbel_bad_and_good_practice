import 'package:flutter/material.dart';

/// Кейс 3: Правильное использование Key в списках
///
/// Проблема в bad_case:
/// — В качестве key используется index: `ValueKey(index)`.
/// — Когда элемент удаляется, индексы всех последующих элементов сдвигаются.
/// — Flutter думает, что изменился не тот элемент → состояние чекбоксов
///   «перескакивает» на соседние элементы.
/// — Классический баг: отметил задачу ✓, удалил другую — галочка уехала.
///
/// Правило: Key должен быть привязан к данным (id, уникальное значение),
/// а не к позиции в списке.

class Task {
  // У каждой задачи есть уникальный идентификатор
  final String id;
  final String title;

  Task({required this.id, required this.title});
}

class TaskListScreen extends StatefulWidget {
  const TaskListScreen({super.key});

  @override
  State<TaskListScreen> createState() => _TaskListScreenState();
}

class _TaskListScreenState extends State<TaskListScreen> {
  List<Task> tasks = [
    Task(id: '1', title: 'Купить молоко'),
    Task(id: '2', title: 'Позвонить маме'),
    Task(id: '3', title: 'Сделать ДЗ'),
    Task(id: '4', title: 'Почитать книгу'),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Мои задачи')),
      body: ListView.builder(
        itemCount: tasks.length,
        itemBuilder: (context, index) {
          final task = tasks[index];
          return Dismissible(
            // ValueKey привязан к id задачи — уникален и стабилен.
            // При удалении любого элемента Flutter точно знает,
            // какой виджет убрать, а какие оставить с их состоянием.
            key: ValueKey(task.id),
            onDismissed: (direction) {
              setState(() => tasks.removeAt(index));
            },
            child: TaskTile(
              // key на самом виджете тоже по id —
              // гарантирует сохранение State при переупорядочивании
              key: ValueKey(task.id),
              title: task.title,
            ),
          );
        },
      ),
    );
  }
}

class TaskTile extends StatefulWidget {
  final String title;

  const TaskTile({super.key, required this.title});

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
