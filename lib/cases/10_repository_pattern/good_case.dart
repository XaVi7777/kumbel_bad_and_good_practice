import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Кейс 10: Паттерн Repository — изоляция источников данных
///
/// Проблема в bad_case:
/// — BLoC напрямую использует http, SharedPreferences, jsonDecode.
/// — BLoC знает про URL, заголовки, структуру JSON — не его дело.
/// — Код дублируется: headers, token-логика, URL повторяются.
/// — Невозможно подменить API на моки в тестах.
/// — Если API изменится (v2 → v3) — придётся менять BLoC.
///
/// Решение: Repository инкапсулирует работу с данными.
/// BLoC вызывает repository.getProfile() и не знает откуда данные.

// --- Модель ---
class UserProfile {
  final String name;
  final String email;
  final String avatarUrl;

  const UserProfile({
    required this.name,
    required this.email,
    required this.avatarUrl,
  });
}

// --- Абстрактный репозиторий (контракт) ---
// BLoC зависит от интерфейса, а не от реализации.
// В тестах подставляем FakeProfileRepository.
abstract class ProfileRepository {
  Future<UserProfile> getProfile();
  Future<void> updateProfile({required String name, required String email});
  Future<void> logout();
}

// --- Реализация: вся «грязная» работа с API здесь ---
class ProfileRepositoryImpl implements ProfileRepository {
  final http.Client _client;
  final SharedPreferences _prefs;

  // Зависимости через конструктор — легко подменить в тестах
  ProfileRepositoryImpl({required http.Client client, required SharedPreferences prefs})
      : _client = client,
        _prefs = prefs;

  static const _baseUrl = 'https://api.myapp.com/v2';

  // Приватный метод — авторизационные заголовки в одном месте
  Map<String, String> get _headers => {
        'Authorization': 'Bearer ${_prefs.getString('auth_token') ?? ''}',
        'Content-Type': 'application/json',
      };

  @override
  Future<UserProfile> getProfile() async {
    final response = await _client.get(
      Uri.parse('$_baseUrl/users/me'),
      headers: _headers,
    );

    if (response.statusCode == 401) {
      await _prefs.remove('auth_token');
      throw SessionExpiredError();
    }

    if (response.statusCode != 200) {
      throw ServerError(response.statusCode);
    }

    // Парсинг JSON — ответственность репозитория, не BLoC
    final data = jsonDecode(response.body);
    final profile = data['user']['profile'];
    final contact = data['user']['contact'];

    return UserProfile(
      name: '${profile['first_name']} ${profile['last_name']}',
      email: contact['email'],
      avatarUrl: profile['avatar']?['url'] ?? '',
    );
  }

  @override
  Future<void> updateProfile({
    required String name,
    required String email,
  }) async {
    final parts = name.split(' ');
    final response = await _client.put(
      Uri.parse('$_baseUrl/users/me'),
      headers: _headers,
      body: jsonEncode({
        'first_name': parts.first,
        'last_name': parts.length > 1 ? parts.last : '',
        'email': email,
      }),
    );

    if (response.statusCode != 200) {
      throw ServerError(response.statusCode);
    }
  }

  @override
  Future<void> logout() async {
    await _prefs.remove('auth_token');
  }
}

class SessionExpiredError implements Exception {}

class ServerError implements Exception {
  final int statusCode;
  ServerError(this.statusCode);
}

// --- Состояния ---
sealed class ProfileState {}

class ProfileInitial extends ProfileState {}

class ProfileLoading extends ProfileState {}

class ProfileLoaded extends ProfileState {
  final UserProfile profile;
  ProfileLoaded(this.profile);
}

class ProfileError extends ProfileState {
  final String message;
  ProfileError(this.message);
}

// --- События ---
sealed class ProfileEvent {}

class ProfileLoadRequested extends ProfileEvent {}

class ProfileUpdateRequested extends ProfileEvent {
  final String name;
  final String email;
  ProfileUpdateRequested({required this.name, required this.email});
}

class ProfileLogoutRequested extends ProfileEvent {}

// --- BLoC: чистый, не знает ни про HTTP, ни про JSON ---
class ProfileBloc extends Bloc<ProfileEvent, ProfileState> {
  final ProfileRepository _repository; // зависит от абстракции

  ProfileBloc({required ProfileRepository repository})
      : _repository = repository,
        super(ProfileInitial()) {
    on<ProfileLoadRequested>(_onLoadRequested);
    on<ProfileUpdateRequested>(_onUpdateRequested);
    on<ProfileLogoutRequested>(_onLogoutRequested);
  }

  Future<void> _onLoadRequested(
    ProfileLoadRequested event,
    Emitter<ProfileState> emit,
  ) async {
    emit(ProfileLoading());
    try {
      final profile = await _repository.getProfile();
      emit(ProfileLoaded(profile));
    } on SessionExpiredError {
      emit(ProfileError('Сессия истекла. Войдите снова'));
    } on ServerError catch (e) {
      emit(ProfileError('Ошибка сервера: ${e.statusCode}'));
    }
  }

  Future<void> _onUpdateRequested(
    ProfileUpdateRequested event,
    Emitter<ProfileState> emit,
  ) async {
    try {
      await _repository.updateProfile(name: event.name, email: event.email);
      add(ProfileLoadRequested()); // перезагружаем профиль
    } on ServerError {
      emit(ProfileError('Не удалось обновить профиль'));
    }
  }

  Future<void> _onLogoutRequested(
    ProfileLogoutRequested event,
    Emitter<ProfileState> emit,
  ) async {
    await _repository.logout();
    emit(ProfileInitial());
  }
}
