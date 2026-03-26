import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

class ProfileState {
  final String name;
  final String email;
  final String avatarUrl;
  final bool isLoading;
  final String? error;

  ProfileState({
    this.name = '',
    this.email = '',
    this.avatarUrl = '',
    this.isLoading = false,
    this.error,
  });
}

sealed class ProfileEvent {}
class LoadProfile extends ProfileEvent {}
class UpdateProfile extends ProfileEvent {
  final String name;
  final String email;
  UpdateProfile(this.name, this.email);
}
class Logout extends ProfileEvent {}

class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  ProfileBloc() : super(ProfileState()) {
    on<LoadProfile>((event, emit) async {
      emit(ProfileState(isLoading: true));

      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';

      final response = await http.get(
        Uri.parse('https://api.myapp.com/v2/users/me'),
        headers: {'Authorization': 'Bearer $token'},
      );

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        emit(ProfileState(
          name: data['user']['profile']['first_name'] + ' ' + data['user']['profile']['last_name'],
          email: data['user']['contact']['email'],
          avatarUrl: data['user']['profile']['avatar']['url'] ?? '',
        ));
      } else if (response.statusCode == 401) {
        await prefs.remove('auth_token');
        emit(ProfileState(error: 'Сессия истекла'));
      } else {
        emit(ProfileState(error: 'Ошибка: ${response.statusCode}'));
      }
    });

    on<UpdateProfile>((event, emit) async {
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString('auth_token') ?? '';

      final response = await http.put(
        Uri.parse('https://api.myapp.com/v2/users/me'),
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
        body: jsonEncode({
          'first_name': event.name.split(' ').first,
          'last_name': event.name.split(' ').last,
          'email': event.email,
        }),
      );

      if (response.statusCode == 200) {
        add(LoadProfile());
      } else {
        emit(ProfileState(
          name: state.name,
          email: state.email,
          error: 'Не удалось обновить',
        ));
      }
    });

    on<Logout>((event, emit) async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove('auth_token');
      emit(ProfileState());
    });
  }
}
