import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:async';

class UserEvent {
  final String type;
  final Map<String, dynamic>? data;

  UserEvent(this.type, {this.data});
}

class UserState {
  final List<Map<String, dynamic>> users;
  final bool isLoading;
  final String? error;

  UserState({this.users = const [], this.isLoading = false, this.error});
}

class UserBloc extends Bloc<UserEvent, UserState> {
  UserBloc() : super(UserState()) {
    on<UserEvent>((event, emit) async {
      switch (event.type) {
        case 'load':
          emit(UserState(isLoading: true));
          await Future.delayed(Duration(seconds: 1));
          emit(UserState(users: [
            {'name': 'Иван', 'email': 'ivan@mail.ru'},
            {'name': 'Мария', 'email': 'maria@mail.ru'},
          ]));
          break;

        case 'delete':
          final id = event.data?['id'];
          final updated = state.users.where((u) => u['id'] != id).toList();
          emit(UserState(users: updated));
          break;

        case 'search':
          final query = event.data?['query'] as String? ?? '';
          emit(UserState(isLoading: true));
          await Future.delayed(Duration(milliseconds: 300));
          final filtered = state.users
              .where((u) => u['name'].toString().contains(query))
              .toList();
          emit(UserState(users: filtered));
          break;

        default:
          break;
      }
    });
  }
}

class UserScreen extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => UserBloc()..add(UserEvent('load')),
      child: Builder(
        builder: (context) {
          return Scaffold(
            appBar: AppBar(title: Text('Пользователи')),
            body: Column(
              children: [
                TextField(
                  onChanged: (q) =>
                      context.read<UserBloc>().add(UserEvent('search', data: {'query': q})),
                ),
                Expanded(
                  child: BlocBuilder<UserBloc, UserState>(
                    builder: (context, state) {
                      if (state.isLoading) return Center(child: CircularProgressIndicator());
                      return ListView(
                        children: state.users
                            .map((u) => ListTile(title: Text(u['name'] ?? '')))
                            .toList(),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
