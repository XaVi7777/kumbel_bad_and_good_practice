import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';

/// Кейс 8: Правильная работа с событиями BLoC
///
/// Проблема в bad_case:
/// — Одно событие UserEvent с полем type: String — «универсальное».
/// — switch по строке: нет проверки компилятора, легко опечататься.
/// — Данные передаются через Map<String, dynamic> — нет типобезопасности.
/// — Нет debounce на поиске — каждая буква = запрос.
/// — Неизвестный тип молча игнорируется.
///
/// Решение: sealed-классы событий + EventTransformer для debounce.

// --- Модель ---
class User {
  final String id;
  final String name;
  final String email;

  const User({required this.id, required this.name, required this.email});
}

// --- События: sealed-класс, компилятор проверяет полноту switch ---
sealed class UserEvent {}

class UserLoadRequested extends UserEvent {}

class UserDeleteRequested extends UserEvent {
  // Типизированные параметры — не Map<String, dynamic>
  final String userId;
  UserDeleteRequested(this.userId);
}

class UserSearchQueryChanged extends UserEvent {
  final String query;
  UserSearchQueryChanged(this.query);
}

// --- Состояния ---
sealed class UserState {}

class UserInitial extends UserState {}

class UserLoading extends UserState {}

class UserLoaded extends UserState {
  final List<User> users;
  final List<User> allUsers; // полный список для фильтрации
  UserLoaded({required this.users, required this.allUsers});
}

class UserError extends UserState {
  final String message;
  UserError(this.message);
}

// --- BLoC ---
class UserBloc extends Bloc<UserEvent, UserState> {
  UserBloc() : super(UserInitial()) {
    on<UserLoadRequested>(_onLoadRequested);
    on<UserDeleteRequested>(_onDeleteRequested);

    // EventTransformer: debounce для поиска — ждём 300мс после
    // последнего ввода, и только тогда фильтруем.
    // Без debounce при слове "Иван" будет 4 фильтрации: И, Ив, Ива, Иван
    on<UserSearchQueryChanged>(
      _onSearchQueryChanged,
      transformer: _debounce(const Duration(milliseconds: 300)),
    );
  }

  // Собственный debounce-transformer
  EventTransformer<T> _debounce<T>(Duration duration) {
    return (events, mapper) =>
        events.debounce(duration).asyncExpand(mapper);
  }

  Future<void> _onLoadRequested(
    UserLoadRequested event,
    Emitter<UserState> emit,
  ) async {
    emit(UserLoading());
    await Future.delayed(const Duration(seconds: 1));

    final users = [
      const User(id: '1', name: 'Иван', email: 'ivan@mail.ru'),
      const User(id: '2', name: 'Мария', email: 'maria@mail.ru'),
    ];

    emit(UserLoaded(users: users, allUsers: users));
  }

  void _onDeleteRequested(
    UserDeleteRequested event,
    Emitter<UserState> emit,
  ) {
    final current = state;
    if (current is! UserLoaded) return;

    final updated = current.allUsers.where((u) => u.id != event.userId).toList();
    emit(UserLoaded(users: updated, allUsers: updated));
  }

  void _onSearchQueryChanged(
    UserSearchQueryChanged event,
    Emitter<UserState> emit,
  ) {
    final current = state;
    if (current is! UserLoaded) return;

    if (event.query.isEmpty) {
      emit(UserLoaded(users: current.allUsers, allUsers: current.allUsers));
      return;
    }

    final filtered = current.allUsers
        .where((u) => u.name.toLowerCase().contains(event.query.toLowerCase()))
        .toList();

    emit(UserLoaded(users: filtered, allUsers: current.allUsers));
  }
}

// Расширение для debounce на Stream
extension _DebounceStream<T> on Stream<T> {
  Stream<T> debounce(Duration duration) {
    Timer? timer;
    // ignore: close_sinks
    final controller = StreamController<T>();
    listen((event) {
      timer?.cancel();
      timer = Timer(duration, () => controller.add(event));
    }, onDone: () {
      timer?.cancel();
      controller.close();
    });
    return controller.stream;
  }
}

// --- UI ---
class UserScreen extends StatelessWidget {
  const UserScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => UserBloc()..add(UserLoadRequested()),
      child: const _UserView(),
    );
  }
}

class _UserView extends StatelessWidget {
  const _UserView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Пользователи')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(8),
            child: TextField(
              decoration: const InputDecoration(
                hintText: 'Поиск...',
                prefixIcon: Icon(Icons.search),
              ),
              onChanged: (q) =>
                  context.read<UserBloc>().add(UserSearchQueryChanged(q)),
            ),
          ),
          Expanded(
            child: BlocBuilder<UserBloc, UserState>(
              builder: (context, state) {
                return switch (state) {
                  UserInitial() || UserLoading() =>
                    const Center(child: CircularProgressIndicator()),
                  UserError(:final message) =>
                    Center(child: Text(message)),
                  UserLoaded(:final users) => ListView.builder(
                      itemCount: users.length,
                      itemBuilder: (context, index) {
                        final user = users[index];
                        return ListTile(
                          title: Text(user.name),
                          subtitle: Text(user.email),
                          trailing: IconButton(
                            icon: const Icon(Icons.delete),
                            onPressed: () => context
                                .read<UserBloc>()
                                .add(UserDeleteRequested(user.id)),
                          ),
                        );
                      },
                    ),
                };
              },
            ),
          ),
        ],
      ),
    );
  }
}
