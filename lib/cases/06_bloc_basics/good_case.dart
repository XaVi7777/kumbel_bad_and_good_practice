import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_bloc/flutter_bloc.dart';

/// Кейс 6: Базовый BLoC — выносим логику из виджета
///
/// Проблема в bad_case:
/// — Сетевые запросы, фильтрация, сортировка — всё в State виджета.
/// — UI и бизнес-логика неразделимы: нельзя тестировать отдельно.
/// — При каждом setState весь экран перестраивается.
/// — Удаление статьи не синхронизировано с сервером.
///
/// Решение: BLoC отвечает за логику, виджет — только за отображение.
/// BLoC можно тестировать без Flutter, без виджетов, без context.

// --- Модель ---
class Article {
  final String id;
  final String title;
  final String date;

  const Article({required this.id, required this.title, required this.date});

  factory Article.fromJson(Map<String, dynamic> json) {
    return Article(
      id: json['id'],
      title: json['title'],
      date: json['date'],
    );
  }
}

// --- События: описываем ЧТО произошло, а не КАК реагировать ---
sealed class NewsEvent {}

class NewsLoadRequested extends NewsEvent {
  final String category;
  NewsLoadRequested({this.category = 'all'});
}

class NewsDeleteRequested extends NewsEvent {
  final String articleId;
  NewsDeleteRequested(this.articleId);
}

// --- Состояния: описываем В КАКОМ СОСТОЯНИИ экран ---
sealed class NewsState {}

class NewsInitial extends NewsState {}

class NewsLoading extends NewsState {}

class NewsLoaded extends NewsState {
  final List<Article> articles;
  final String category;
  NewsLoaded({required this.articles, required this.category});
}

class NewsError extends NewsState {
  final String message;
  final String category;
  NewsError({required this.message, required this.category});
}

// --- BLoC: вся логика, тестируется отдельно от UI ---
class NewsBloc extends Bloc<NewsEvent, NewsState> {
  NewsBloc() : super(NewsInitial()) {
    on<NewsLoadRequested>(_onLoadRequested);
    on<NewsDeleteRequested>(_onDeleteRequested);
  }

  Future<void> _onLoadRequested(
    NewsLoadRequested event,
    Emitter<NewsState> emit,
  ) async {
    emit(NewsLoading());

    try {
      final url = event.category == 'all'
          ? 'https://api.news.com/articles'
          : 'https://api.news.com/articles?cat=${event.category}';

      final response = await http.get(Uri.parse(url));

      if (response.statusCode != 200) {
        throw Exception('Ошибка сервера: ${response.statusCode}');
      }

      final data = jsonDecode(response.body) as List;
      final articles = data
          .where((item) => item['isPublished'] == true)
          .map((json) => Article.fromJson(json))
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date));

      emit(NewsLoaded(articles: articles, category: event.category));
    } catch (e) {
      emit(NewsError(message: e.toString(), category: event.category));
    }
  }

  Future<void> _onDeleteRequested(
    NewsDeleteRequested event,
    Emitter<NewsState> emit,
  ) async {
    final currentState = state;
    if (currentState is! NewsLoaded) return;

    // Обновляем UI и (в реальном проекте) вызываем API удаления
    final updated =
        currentState.articles.where((a) => a.id != event.articleId).toList();
    emit(NewsLoaded(articles: updated, category: currentState.category));
  }
}

// --- UI: только отображение, реагирует на состояния ---
class NewsScreen extends StatelessWidget {
  const NewsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      // BLoC создаётся здесь и автоматически закрывается при выходе
      create: (_) => NewsBloc()..add(NewsLoadRequested()),
      child: const _NewsView(),
    );
  }
}

class _NewsView extends StatelessWidget {
  const _NewsView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Новости'),
        actions: [
          PopupMenuButton<String>(
            onSelected: (cat) =>
                context.read<NewsBloc>().add(NewsLoadRequested(category: cat)),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'all', child: Text('Все')),
              PopupMenuItem(value: 'tech', child: Text('Технологии')),
              PopupMenuItem(value: 'sport', child: Text('Спорт')),
            ],
          ),
        ],
      ),
      // BlocBuilder перестраивает только body, а не весь Scaffold
      body: BlocBuilder<NewsBloc, NewsState>(
        builder: (context, state) {
          return switch (state) {
            NewsInitial() || NewsLoading() =>
              const Center(child: CircularProgressIndicator()),
            NewsError(:final message, :final category) => Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(message, style: const TextStyle(color: Colors.red)),
                    ElevatedButton(
                      onPressed: () => context
                          .read<NewsBloc>()
                          .add(NewsLoadRequested(category: category)),
                      child: const Text('Повторить'),
                    ),
                  ],
                ),
              ),
            NewsLoaded(:final articles) => ListView.builder(
                itemCount: articles.length,
                itemBuilder: (context, index) {
                  final article = articles[index];
                  return ListTile(
                    title: Text(article.title),
                    subtitle: Text(article.date),
                    trailing: IconButton(
                      icon: const Icon(Icons.delete),
                      onPressed: () => context
                          .read<NewsBloc>()
                          .add(NewsDeleteRequested(article.id)),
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
