import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

/// Кейс 9: Правильная обработка ошибок в BLoC
///
/// Проблема в bad_case:
/// — catch(e) ловит ВСЁ: и сеть, и парсинг, и null — невозможно
///   показать пользователю адекватное сообщение.
/// — e.toString() → «SocketException: ...» — бесполезно для пользователя.
/// — Ошибка добавления товара молча проглатывается (print).
/// — После успешного добавления список не обновляется.
///
/// Решение: типизированные ошибки + разные сообщения для пользователя +
/// побочные эффекты через BlocListener.

// --- Модель ---
class Product {
  final String id;
  final String name;
  final double price;

  const Product({required this.id, required this.name, required this.price});

  factory Product.fromJson(Map<String, dynamic> json) {
    return Product(id: json['id'], name: json['name'], price: json['price']);
  }
}

// --- Типизированные ошибки ---
// Каждый тип ошибки → понятное сообщение для пользователя
sealed class AppError {
  String get userMessage;
}

class NetworkError extends AppError {
  @override
  String get userMessage => 'Нет подключения к интернету';
}

class ServerError extends AppError {
  final int statusCode;
  ServerError(this.statusCode);

  @override
  String get userMessage => 'Ошибка сервера ($statusCode). Попробуйте позже';
}

class ParseError extends AppError {
  @override
  String get userMessage => 'Не удалось обработать ответ сервера';
}

// --- События ---
sealed class ProductEvent {}

class ProductsLoadRequested extends ProductEvent {}

class ProductAddRequested extends ProductEvent {
  final String name;
  final double price;
  ProductAddRequested({required this.name, required this.price});
}

// --- Состояния ---
sealed class ProductState {}

class ProductInitial extends ProductState {}

class ProductLoading extends ProductState {}

class ProductLoaded extends ProductState {
  final List<Product> products;
  ProductLoaded(this.products);
}

class ProductError extends ProductState {
  final AppError error; // типизированная ошибка, а не String
  ProductError(this.error);
}

// Отдельное состояние для побочных эффектов (SnackBar, навигация)
// Используется через BlocListener, а не BlocBuilder
class ProductActionState extends ProductState {}

class ProductAddedSuccess extends ProductActionState {}

class ProductAddFailed extends ProductActionState {
  final AppError error;
  ProductAddFailed(this.error);
}

// --- BLoC ---
class ProductBloc extends Bloc<ProductEvent, ProductState> {
  ProductBloc() : super(ProductInitial()) {
    on<ProductsLoadRequested>(_onLoadRequested);
    on<ProductAddRequested>(_onAddRequested);
  }

  Future<void> _onLoadRequested(
    ProductsLoadRequested event,
    Emitter<ProductState> emit,
  ) async {
    emit(ProductLoading());

    try {
      final response =
          await http.get(Uri.parse('https://api.shop.com/products'));

      if (response.statusCode != 200) {
        // Ошибка сервера — отдельный тип
        emit(ProductError(ServerError(response.statusCode)));
        return;
      }

      final data = jsonDecode(response.body) as List;
      final products = data.map((json) => Product.fromJson(json)).toList();
      emit(ProductLoaded(products));
    } on SocketException {
      // Нет сети — понятное сообщение
      emit(ProductError(NetworkError()));
    } on FormatException {
      // Кривой JSON — отдельный тип
      emit(ProductError(ParseError()));
    }
  }

  Future<void> _onAddRequested(
    ProductAddRequested event,
    Emitter<ProductState> emit,
  ) async {
    try {
      final response = await http.post(
        Uri.parse('https://api.shop.com/products'),
        body: jsonEncode({'name': event.name, 'price': event.price}),
      );

      if (response.statusCode != 201) {
        emit(ProductAddFailed(ServerError(response.statusCode)));
        return;
      }

      // Сообщаем UI об успехе
      emit(ProductAddedSuccess());
      // Перезагружаем список — UI увидит новый товар
      add(ProductsLoadRequested());
    } on SocketException {
      emit(ProductAddFailed(NetworkError()));
    }
  }
}

// --- UI ---
class ProductScreen extends StatelessWidget {
  const ProductScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductBloc()..add(ProductsLoadRequested()),
      child: const _ProductView(),
    );
  }
}

class _ProductView extends StatelessWidget {
  const _ProductView();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Товары')),
      // BlocListener — для побочных эффектов (SnackBar), не перестраивает UI
      body: BlocListener<ProductBloc, ProductState>(
        // listenWhen — слушаем только action-состояния
        listenWhen: (_, current) => current is ProductActionState,
        listener: (context, state) {
          if (state is ProductAddedSuccess) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Товар добавлен!')),
            );
          } else if (state is ProductAddFailed) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text(state.error.userMessage)),
            );
          }
        },
        child: BlocBuilder<ProductBloc, ProductState>(
          // buildWhen — НЕ перестраиваем UI на action-состояниях
          buildWhen: (_, current) => current is! ProductActionState,
          builder: (context, state) {
            return switch (state) {
              ProductInitial() || ProductLoading() =>
                const Center(child: CircularProgressIndicator()),
              // Показываем понятное сообщение вместо стектрейса
              ProductError(:final error) => Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline,
                          size: 48, color: Colors.red),
                      const SizedBox(height: 16),
                      Text(error.userMessage),
                      const SizedBox(height: 8),
                      ElevatedButton(
                        onPressed: () => context
                            .read<ProductBloc>()
                            .add(ProductsLoadRequested()),
                        child: const Text('Повторить'),
                      ),
                    ],
                  ),
                ),
              ProductLoaded(:final products) => ListView.builder(
                  itemCount: products.length,
                  itemBuilder: (context, index) {
                    final product = products[index];
                    return ListTile(
                      title: Text(product.name),
                      subtitle: Text('${product.price} ₽'),
                    );
                  },
                ),
              // action-состояния не рендерим (отфильтрованы buildWhen)
              _ => const SizedBox.shrink(),
            };
          },
        ),
      ),
    );
  }
}
