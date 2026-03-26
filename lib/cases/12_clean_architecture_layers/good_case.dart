import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Кейс 12: Чистая архитектура — разделение на слои
///
/// Проблема в bad_case:
/// — Всё в одном файле: HTTP, бизнес-логика, UI.
/// — UI делает API-вызовы напрямую.
/// — Бизнес-правила (фильтрация, сортировка, предупреждения)
///   разбросаны по виджету.
/// — Невозможно тестировать отдельные слои.
///
/// Решение: три слоя Clean Architecture:
/// 1. Data  — откуда берём данные (API, кеш, БД)
/// 2. Domain — бизнес-правила (модели, use cases)
/// 3. Presentation — UI + BLoC (отображение)
///
/// В реальном проекте каждый слой — отдельная папка.
/// Здесь для наглядности всё в одном файле с разделителями.

// ════════════════════════════════════════════════
// СЛОЙ 1: DOMAIN (бизнес-логика, не зависит ни от чего)
// ════════════════════════════════════════════════

// --- Модель предметной области ---
class Todo {
  final String id;
  final String title;
  final String description;
  final int priority;
  final bool isCompleted;

  const Todo({
    required this.id,
    required this.title,
    required this.description,
    required this.priority,
    required this.isCompleted,
  });

  // Бизнес-правило: цвет приоритета — это свойство модели
  Color get priorityColor {
    if (priority >= 8) return Colors.red;
    if (priority >= 5) return Colors.orange;
    return Colors.green;
  }
}

// --- Контракт репозитория (domain не знает про HTTP) ---
abstract class TodoRepository {
  Future<List<Todo>> getTodos();
  Future<void> completeTodo(String id);
}

// --- Use Case: бизнес-правила в одном месте ---
// Фильтрация и сортировка — это доменная логика,
// а не ответственность UI или BLoC.
class GetActiveTodos {
  final TodoRepository _repository;

  GetActiveTodos(this._repository);

  static const int warningThreshold = 10;

  Future<ActiveTodosResult> call() async {
    final allTodos = await _repository.getTodos();

    final activeTodos = allTodos
        .where((t) => !t.isCompleted)
        .toList()
      ..sort((a, b) => b.priority.compareTo(a.priority));

    return ActiveTodosResult(
      todos: activeTodos,
      hasTooMany: activeTodos.length > warningThreshold,
    );
  }
}

class ActiveTodosResult {
  final List<Todo> todos;
  final bool hasTooMany; // бизнес-правило: "слишком много задач"

  ActiveTodosResult({required this.todos, required this.hasTooMany});
}

// ════════════════════════════════════════════════
// СЛОЙ 2: DATA (реализация работы с данными)
// ════════════════════════════════════════════════

class TodoRepositoryImpl implements TodoRepository {
  final http.Client _client;
  final String _token;

  TodoRepositoryImpl({required http.Client client, required String token})
      : _client = client,
        _token = token;

  Map<String, String> get _headers => {
        'Authorization': 'Bearer $_token',
        'Content-Type': 'application/json',
      };

  @override
  Future<List<Todo>> getTodos() async {
    final response = await _client.get(
      Uri.parse('https://api.myapp.com/todos'),
      headers: _headers,
    );

    final data = jsonDecode(response.body) as List;

    // Data-слой отвечает за маппинг JSON → модель
    return data
        .map((json) => Todo(
              id: json['id'],
              title: json['title'] ?? '',
              description: json['description'] ?? '',
              priority: json['priority'] ?? 0,
              isCompleted: json['isCompleted'] ?? false,
            ))
        .toList();
  }

  @override
  Future<void> completeTodo(String id) async {
    await _client.patch(
      Uri.parse('https://api.myapp.com/todos/$id'),
      headers: _headers,
      body: jsonEncode({'isCompleted': true}),
    );
  }
}

// ════════════════════════════════════════════════
// СЛОЙ 3: PRESENTATION (BLoC + UI)
// ════════════════════════════════════════════════

// --- События ---
sealed class TodoEvent {}

class TodosLoadRequested extends TodoEvent {}

class TodoCompletionRequested extends TodoEvent {
  final String todoId;
  TodoCompletionRequested(this.todoId);
}

// --- Состояния ---
sealed class TodoState {}

class TodoInitial extends TodoState {}

class TodoLoading extends TodoState {}

class TodoLoaded extends TodoState {
  final List<Todo> todos;
  final bool hasTooMany;
  TodoLoaded({required this.todos, required this.hasTooMany});
}

class TodoError extends TodoState {
  final String message;
  TodoError(this.message);
}

// --- BLoC: оркестрирует, но не содержит бизнес-логику ---
class TodoBloc extends Bloc<TodoEvent, TodoState> {
  final GetActiveTodos _getActiveTodos;
  final TodoRepository _repository;

  TodoBloc({
    required GetActiveTodos getActiveTodos,
    required TodoRepository repository,
  })  : _getActiveTodos = getActiveTodos,
        _repository = repository,
        super(TodoInitial()) {
    on<TodosLoadRequested>(_onLoadRequested);
    on<TodoCompletionRequested>(_onCompletionRequested);
  }

  Future<void> _onLoadRequested(
    TodosLoadRequested event,
    Emitter<TodoState> emit,
  ) async {
    emit(TodoLoading());
    try {
      // BLoC вызывает use case — не знает про фильтрацию/сортировку
      final result = await _getActiveTodos();
      emit(TodoLoaded(todos: result.todos, hasTooMany: result.hasTooMany));
    } catch (e) {
      emit(TodoError('Не удалось загрузить задачи'));
    }
  }

  Future<void> _onCompletionRequested(
    TodoCompletionRequested event,
    Emitter<TodoState> emit,
  ) async {
    try {
      await _repository.completeTodo(event.todoId);
      add(TodosLoadRequested()); // перезагружаем список
    } catch (e) {
      emit(TodoError('Не удалось завершить задачу'));
    }
  }
}

// --- UI: только отображение ---
class TodoScreen extends StatelessWidget {
  const TodoScreen({super.key});

  @override
  Widget build(BuildContext context) {
    // В реальном проекте BlocProvider создаётся выше, с DI
    return Scaffold(
      appBar: AppBar(title: const Text('Задачи')),
      body: BlocConsumer<TodoBloc, TodoState>(
        // Listener — побочные эффекты (SnackBar)
        listener: (context, state) {
          if (state is TodoLoaded && state.hasTooMany) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('У вас слишком много задач!')),
            );
          }
        },
        // Builder — отрисовка UI
        builder: (context, state) {
          return switch (state) {
            TodoInitial() || TodoLoading() =>
              const Center(child: CircularProgressIndicator()),
            TodoError(:final message) => Center(child: Text(message)),
            TodoLoaded(:final todos) => ListView.builder(
                itemCount: todos.length,
                itemBuilder: (context, index) {
                  final todo = todos[index];
                  return ListTile(
                    leading: CircleAvatar(
                      // Цвет из модели — UI не принимает решение
                      backgroundColor: todo.priorityColor,
                      child: Text('${todo.priority}'),
                    ),
                    title: Text(todo.title),
                    subtitle: Text(todo.description),
                    trailing: Checkbox(
                      value: false,
                      onChanged: (_) => context
                          .read<TodoBloc>()
                          .add(TodoCompletionRequested(todo.id)),
                    ),
                  );
                },
              ),
          };
        },
      ),
    );
  }
}
