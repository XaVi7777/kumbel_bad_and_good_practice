import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Кейс 11: Repository Executor — убираем дублирование обработки ошибок
///
/// Проблема в bad_case:
/// — В каждом методе репозитория одинаковый try-catch.
/// — Одинаковые проверки statusCode (401, 500) дублируются 4 раза.
/// — При добавлении нового метода нужно копировать тот же try-catch.
/// — Легко забыть обработать один из статус-кодов в новом методе.
/// — BLoC тоже дублирует try-catch в каждом обработчике.
///
/// Решение: выносим общую логику выполнения запросов в executor.
/// Один метод, который оборачивает любой запрос: обрабатывает
/// статус-коды, ловит ошибки сети, и возвращает типизированный результат.

// --- Типизированный результат: успех или ошибка ---
// Вместо throw Exception — возвращаем объект.
// BLoC не пишет try-catch, а делает switch по результату.
sealed class Result<T> {
  const Result();
}

class Success<T> extends Result<T> {
  final T data;
  const Success(this.data);
}

class Failure<T> extends Result<T> {
  final AppError error;
  const Failure(this.error);
}

// --- Типы ошибок ---
sealed class AppError {
  String get userMessage;
}

class NetworkError extends AppError {
  @override
  String get userMessage => 'Нет подключения к интернету';
}

class UnauthorizedError extends AppError {
  @override
  String get userMessage => 'Сессия истекла. Войдите снова';
}

class NotFoundError extends AppError {
  @override
  String get userMessage => 'Не найдено';
}

class ServerError extends AppError {
  @override
  String get userMessage => 'Ошибка сервера. Попробуйте позже';
}

class UnknownError extends AppError {
  final String details;
  UnknownError(this.details);

  @override
  String get userMessage => 'Что-то пошло не так';
}

// --- Executor: общая логика в одном месте ---
// Любой метод репозитория вызывает executor вместо try-catch.
class ApiExecutor {
  final http.Client _client;

  ApiExecutor(this._client);

  /// Выполняет HTTP-запрос, обрабатывает ошибки, парсит ответ.
  /// [request] — функция, которая делает запрос.
  /// [parser] — функция, которая парсит тело ответа в нужный тип.
  /// [expectedStatus] — успешный статус-код (по умолчанию 200).
  Future<Result<T>> execute<T>({
    required Future<http.Response> Function(http.Client client) request,
    required T Function(String body) parser,
    int expectedStatus = 200,
  }) async {
    try {
      final response = await request(_client);

      if (response.statusCode == expectedStatus) {
        return Success(parser(response.body));
      }

      // Обработка статус-кодов — ОДИН РАЗ на весь проект
      return Failure(switch (response.statusCode) {
        401 => UnauthorizedError(),
        404 => NotFoundError(),
        500 => ServerError(),
        _ => UnknownError('HTTP ${response.statusCode}'),
      });
    } on SocketException {
      return Failure(NetworkError());
    } catch (e) {
      return Failure(UnknownError(e.toString()));
    }
  }

  /// Для запросов без тела ответа (DELETE, PUT без результата)
  Future<Result<void>> executeVoid({
    required Future<http.Response> Function(http.Client client) request,
    int expectedStatus = 200,
  }) async {
    return execute(
      request: request,
      parser: (_) {},
      expectedStatus: expectedStatus,
    );
  }
}

// --- Модель ---
class Post {
  final String id;
  final String title;
  final String body;

  const Post({required this.id, required this.title, required this.body});

  factory Post.fromJson(Map<String, dynamic> json) {
    return Post(id: json['id'], title: json['title'], body: json['body']);
  }
}

// --- Репозиторий: чистый, без try-catch ---
class PostRepository {
  final ApiExecutor _executor;

  PostRepository(this._executor);

  // Каждый метод — 3-5 строк вместо 15-20
  Future<Result<List<Post>>> getPosts() {
    return _executor.execute(
      request: (client) => client.get(Uri.parse('https://api.app.com/posts')),
      parser: (body) {
        final data = jsonDecode(body) as List;
        return data.map((j) => Post.fromJson(j)).toList();
      },
    );
  }

  Future<Result<Post>> getPostById(String id) {
    return _executor.execute(
      request: (client) => client.get(Uri.parse('https://api.app.com/posts/$id')),
      parser: (body) => Post.fromJson(jsonDecode(body)),
    );
  }

  Future<Result<void>> createPost(String title, String body) {
    return _executor.executeVoid(
      request: (client) => client.post(
        Uri.parse('https://api.app.com/posts'),
        body: jsonEncode({'title': title, 'body': body}),
      ),
      expectedStatus: 201,
    );
  }

  Future<Result<void>> deletePost(String id) {
    return _executor.executeVoid(
      request: (client) => client.delete(Uri.parse('https://api.app.com/posts/$id')),
    );
  }
}

// --- Состояния ---
sealed class PostState {}

class PostInitial extends PostState {}

class PostLoading extends PostState {}

class PostLoaded extends PostState {
  final List<Post> posts;
  PostLoaded(this.posts);
}

class PostError extends PostState {
  final AppError error;
  PostError(this.error);
}

// --- События ---
sealed class PostEvent {}

class PostsLoadRequested extends PostEvent {}

class PostDeleteRequested extends PostEvent {
  final String id;
  PostDeleteRequested(this.id);
}

// --- BLoC: без try-catch, switch по Result ---
class PostBloc extends Bloc<PostEvent, PostState> {
  final PostRepository _repository;

  PostBloc(this._repository) : super(PostInitial()) {
    on<PostsLoadRequested>(_onLoadRequested);
    on<PostDeleteRequested>(_onDeleteRequested);
  }

  Future<void> _onLoadRequested(
    PostsLoadRequested event,
    Emitter<PostState> emit,
  ) async {
    emit(PostLoading());

    // Нет try-catch — Result уже содержит ошибку
    final result = await _repository.getPosts();
    switch (result) {
      case Success(:final data):
        emit(PostLoaded(data));
      case Failure(:final error):
        emit(PostError(error));
    }
  }

  Future<void> _onDeleteRequested(
    PostDeleteRequested event,
    Emitter<PostState> emit,
  ) async {
    final result = await _repository.deletePost(event.id);
    switch (result) {
      case Success():
        add(PostsLoadRequested());
      case Failure(:final error):
        emit(PostError(error));
    }
  }
}
