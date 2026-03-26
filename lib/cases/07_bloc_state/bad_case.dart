import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

class CartItem {
  String name;
  int quantity;
  double price;

  CartItem({required this.name, required this.quantity, required this.price});
}

class CartState {
  List<CartItem> items = [];
  double totalPrice = 0;
  bool isLoading = false;
  String? error;
}

class CartCubit extends Cubit<CartState> {
  CartCubit() : super(CartState());

  void addItem(CartItem item) {
    state.items.add(item);
    state.totalPrice += item.price * item.quantity;
    emit(state);
  }

  void removeItem(int index) {
    final item = state.items[index];
    state.totalPrice -= item.price * item.quantity;
    state.items.removeAt(index);
    emit(state);
  }

  void updateQuantity(int index, int newQuantity) {
    final item = state.items[index];
    state.totalPrice -= item.price * item.quantity;
    item.quantity = newQuantity;
    state.totalPrice += item.price * newQuantity;
    emit(state);
  }
}

class CartScreen extends StatelessWidget {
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
                        icon: Icon(Icons.remove),
                        onPressed: () {
                          if (item.quantity > 1) {
                            context.read<CartCubit>().updateQuantity(index, item.quantity - 1);
                          }
                        },
                      ),
                      IconButton(
                        icon: Icon(Icons.add),
                        onPressed: () {
                          context.read<CartCubit>().updateQuantity(index, item.quantity + 1);
                        },
                      ),
                      IconButton(
                        icon: Icon(Icons.delete),
                        onPressed: () => context.read<CartCubit>().removeItem(index),
                      ),
                    ],
                  ),
                );
              },
            ),
            bottomNavigationBar: Padding(
              padding: EdgeInsets.all(16),
              child: Text('Итого: ${state.totalPrice} ₽',
                  style: TextStyle(fontSize: 20)),
            ),
          );
        },
      ),
    );
  }
}
