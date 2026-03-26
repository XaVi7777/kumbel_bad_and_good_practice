import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class Post {
  final String id;
  final String title;
  final String body;

  Post({required this.id, required this.title, required this.body});
}

abstract class PostRepository {
  Future<List<Post>> getPosts();
  Future<Post> getPostById(String id);
  Future<void> createPost(String title, String body);
  Future<void> deletePost(String id);
}

class PostRepositoryImpl implements PostRepository {
  @override
  Future<List<Post>> getPosts() async {
    try {
      final response = await http.get(Uri.parse('https://api.app.com/posts'));
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body) as List;
        return data
            .map((j) => Post(id: j['id'], title: j['title'], body: j['body']))
            .toList();
      } else if (response.statusCode == 401) {
        throw Exception('Не авторизован');
      } else if (response.statusCode == 500) {
        throw Exception('Ошибка сервера');
      } else {
        throw Exception('Неизвестная ошибка: ${response.statusCode}');
      }
    } on http.ClientException {
      throw Exception('Нет подключения к интернету');
    } catch (e) {
      throw Exception('Ошибка: $e');
    }
  }

  @override
  Future<Post> getPostById(String id) async {
    try {
      final response = await http.get(Uri.parse('https://api.app.com/posts/$id'));
      if (response.statusCode == 200) {
        final j = jsonDecode(response.body);
        return Post(id: j['id'], title: j['title'], body: j['body']);
      } else if (response.statusCode == 401) {
        throw Exception('Не авторизован');
      } else if (response.statusCode == 404) {
        throw Exception('Пост не найден');
      } else if (response.statusCode == 500) {
        throw Exception('Ошибка сервера');
      } else {
        throw Exception('Неизвестная ошибка: ${response.statusCode}');
      }
    } on http.ClientException {
      throw Exception('Нет подключения к интернету');
    } catch (e) {
      throw Exception('Ошибка: $e');
    }
  }

  @override
  Future<void> createPost(String title, String body) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.app.com/posts'),
        body: jsonEncode({'title': title, 'body': body}),
      );
      if (response.statusCode == 201) {
        return;
      } else if (response.statusCode == 401) {
        throw Exception('Не авторизован');
      } else if (response.statusCode == 500) {
        throw Exception('Ошибка сервера');
      } else {
        throw Exception('Неизвестная ошибка: ${response.statusCode}');
      }
    } on http.ClientException {
      throw Exception('Нет подключения к интернету');
    } catch (e) {
      throw Exception('Ошибка: $e');
    }
  }

  @override
  Future<void> deletePost(String id) async {
    try {
      final response = await http.delete(Uri.parse('https://api.app.com/posts/$id'));
      if (response.statusCode == 200) {
        return;
      } else if (response.statusCode == 401) {
        throw Exception('Не авторизован');
      } else if (response.statusCode == 500) {
        throw Exception('Ошибка сервера');
      } else {
        throw Exception('Неизвестная ошибка: ${response.statusCode}');
      }
    } on http.ClientException {
      throw Exception('Нет подключения к интернету');
    } catch (e) {
      throw Exception('Ошибка: $e');
    }
  }
}

sealed class PostState {}
class PostInitial extends PostState {}
class PostLoading extends PostState {}
class PostLoaded extends PostState {
  final List<Post> posts;
  PostLoaded(this.posts);
}
class PostError extends PostState {
  final String message;
  PostError(this.message);
}

sealed class PostEvent {}
class PostsLoadRequested extends PostEvent {}
class PostDeleteRequested extends PostEvent {
  final String id;
  PostDeleteRequested(this.id);
}

class PostBloc extends Bloc<PostEvent, PostState> {
  final PostRepository repository;

  PostBloc(this.repository) : super(PostInitial()) {
    on<PostsLoadRequested>((event, emit) async {
      emit(PostLoading());
      try {
        final posts = await repository.getPosts();
        emit(PostLoaded(posts));
      } catch (e) {
        emit(PostError(e.toString()));
      }
    });

    on<PostDeleteRequested>((event, emit) async {
      try {
        await repository.deletePost(event.id);
        add(PostsLoadRequested());
      } catch (e) {
        emit(PostError(e.toString()));
      }
    });
  }
}
