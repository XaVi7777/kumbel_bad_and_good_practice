import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class ProductState {
  final List<Map<String, dynamic>> products;
  final bool isLoading;
  final String? error;

  ProductState({this.products = const [], this.isLoading = false, this.error});
}

sealed class ProductEvent {}
class LoadProducts extends ProductEvent {}
class AddProduct extends ProductEvent {
  final String name;
  final double price;
  AddProduct(this.name, this.price);
}

class ProductBloc extends Bloc<ProductEvent, ProductState> {
  ProductBloc() : super(ProductState()) {
    on<LoadProducts>((event, emit) async {
      emit(ProductState(isLoading: true));

      try {
        final response = await http.get(Uri.parse('https://api.shop.com/products'));
        final data = jsonDecode(response.body);
        emit(ProductState(products: List<Map<String, dynamic>>.from(data)));
      } catch (e) {
        emit(ProductState(error: e.toString()));
      }
    });

    on<AddProduct>((event, emit) async {
      try {
        await http.post(
          Uri.parse('https://api.shop.com/products'),
          body: jsonEncode({'name': event.name, 'price': event.price}),
        );
      } catch (e) {
        print('Error: $e');
      }
    });
  }
}

class ProductScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ProductBloc()..add(LoadProducts()),
      child: BlocBuilder<ProductBloc, ProductState>(
        builder: (context, state) {
          if (state.error != null) {
            return Center(child: Text(state.error!));
          }
          if (state.isLoading) {
            return Center(child: CircularProgressIndicator());
          }
          return ListView.builder(
            itemCount: state.products.length,
            itemBuilder: (context, index) {
              return ListTile(
                title: Text(state.products[index]['name'] ?? ''),
              );
            },
          );
        },
      ),
    );
  }
}
