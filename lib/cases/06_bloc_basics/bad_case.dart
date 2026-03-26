import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class NewsScreen extends StatefulWidget {
  @override
  State<NewsScreen> createState() => _NewsScreenState();
}

class _NewsScreenState extends State<NewsScreen> {
  List<Map<String, dynamic>> news = [];
  bool isLoading = false;
  String? error;
  String selectedCategory = 'all';

  @override
  void initState() {
    super.initState();
    _loadNews();
  }

  Future<void> _loadNews() async {
    setState(() {
      isLoading = true;
      error = null;
    });

    try {
      final url = selectedCategory == 'all'
          ? 'https://api.news.com/articles'
          : 'https://api.news.com/articles?cat=$selectedCategory';

      final response = await http.get(Uri.parse(url));

      if (response.statusCode != 200) {
        throw Exception('Ошибка сервера: ${response.statusCode}');
      }

      final data = jsonDecode(response.body) as List;

      data.sort((a, b) => b['date'].compareTo(a['date']));
      final filtered = data.where((item) => item['isPublished'] == true).toList();

      setState(() {
        news = List<Map<String, dynamic>>.from(filtered);
        isLoading = false;
      });
    } catch (e) {
      setState(() {
        error = e.toString();
        isLoading = false;
      });
    }
  }

  void _changeCategory(String category) {
    setState(() {
      selectedCategory = category;
    });
    _loadNews();
  }

  void _deleteArticle(int index) {
    setState(() {
      news.removeAt(index);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Новости'),
        actions: [
          PopupMenuButton<String>(
            onSelected: _changeCategory,
            itemBuilder: (context) => [
              PopupMenuItem(value: 'all', child: Text('Все')),
              PopupMenuItem(value: 'tech', child: Text('Технологии')),
              PopupMenuItem(value: 'sport', child: Text('Спорт')),
            ],
          ),
        ],
      ),
      body: isLoading
          ? Center(child: CircularProgressIndicator())
          : error != null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(error!, style: TextStyle(color: Colors.red)),
                      ElevatedButton(
                        onPressed: _loadNews,
                        child: Text('Повторить'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  itemCount: news.length,
                  itemBuilder: (context, index) {
                    final article = news[index];
                    return ListTile(
                      title: Text(article['title'] ?? ''),
                      subtitle: Text(article['date'] ?? ''),
                      trailing: IconButton(
                        icon: Icon(Icons.delete),
                        onPressed: () => _deleteArticle(index),
                      ),
                    );
                  },
                ),
    );
  }
}
