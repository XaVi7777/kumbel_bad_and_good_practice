import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

/// Кейс 7: Иммутабельное состояние BLoC
///
/// Проблема в bad_case:
/// — CartState с мутабельными полями (List, double).
/// — emit(state) передаёт тот же объект → BlocBuilder сравнивает
///   ссылки, видит state == state (true) и НЕ перестраивает UI.
/// — Корзина обновляется в памяти, но экран «заморожен».
/// — Это самый частый баг у новичков с BLoC.
///
/// Правило: состояние BLoC всегда иммутабельно.
/// Каждый emit — новый объект. Используйте copyWith.

// --- Иммутабельная модель ---
class CartItem {
  final String name;
  final int quantity;
  final double price;

  const CartItem({
    required this.name,
    required this.quantity,
    required this.price,
  });

  // copyWith для создания изменённой копии
  CartItem copyWith({int? quantity}) {
    return CartItem(
      name: name,
      quantity: quantity ?? this.quantity,
      price: price,
    );
  }
}

// --- Иммутабельное состояние ---
class CartState {
  final List<CartItem> items;

  // final + const → нельзя случайно мутировать
  const CartState({this.items = const []});

  // totalPrice вычисляется из items — единый источник правды,
  // не нужно синхронизировать отдельное поле
  double get totalPrice =>
      items.fold(0, (sum, item) => sum + item.price * item.quantity);

  // copyWith создаёт НОВЫЙ объект — BlocBuilder увидит изменение
  CartState copyWith({List<CartItem>? items}) {
    return CartState(items: items ?? this.items);
  }
}

// --- Cubit с иммутабельными обновлениями ---
class CartCubit extends Cubit<CartState> {
  CartCubit() : super(const CartState());

  void addItem(CartItem item) {
    // Создаём новый список, а не мутируем старый
    emit(state.copyWith(items: [...state.items, item]));
  }

  void removeItem(int index) {
    final updated = [...state.items]..removeAt(index);
    emit(state.copyWith(items: updated));
  }

  void updateQuantity(int index, int newQuantity) {
    final updated = [...state.items];
    // Создаём новый CartItem — не мутируем старый
    updated[index] = updated[index].copyWith(quantity: newQuantity);
    emit(state.copyWith(items: updated));
  }
}

// --- UI ---
class CartScreen extends StatelessWidget {
  const CartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CartCubit(),
      child: BlocBuilder<CartCubit, CartState>(
        builder: (context, state) {
          return Scaffold(
            appBar: AppBar(title: Text('Корзина (${state.items.length})')),
            body: ListView.builder(
              itemCount: state.items.length,
              itemBuilder: (context, index) {
                final item = state.items[index];
                return ListTile(
                  title: Text(item.name),
                  subtitle: Text('${item.price} ₽ × ${item.quantity}'),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        icon: const Icon(Icons.remove),
                        onPressed: item.quantity > 1
                            ? () => context
                                .read<CartCubit>()
                                .updateQuantity(index, item.quantity - 1)
                            : null, // disabled если quantity == 1
                      ),
                      IconButton(
                        icon: const Icon(Icons.add),
                        onPressed: () => context
                            .read<CartCubit>()
                            .updateQuantity(index, item.quantity + 1),
                      ),
                      IconButton(
                        icon: const Icon(Icons.delete),
                        onPressed: () =>
                            context.read<CartCubit>().removeItem(index),
                      ),
                    ],
                  ),
                );
              },
            ),
            bottomNavigationBar: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(
                'Итого: ${state.totalPrice.toStringAsFixed(0)} ₽',
                style: const TextStyle(fontSize: 20),
              ),
            ),
          );
        },
      ),
    );
  }
}
