import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter_bloc/flutter_bloc.dart';

/// Кейс 5: Злоупотребление setState → переход на BLoC
///
/// Проблема в bad_case:
/// — 8 отдельных setState-вызовов разбросаны по файлу.
/// — Бизнес-логика (конвертация температуры, кеш городов)
///   живёт прямо в State виджета.
/// — Невозможно протестировать логику без запуска UI.
/// — Любое изменение setState перестраивает весь экран.
///
/// Правило: если у вас больше 2-3 setState — это сигнал,
/// что пора выносить логику в BLoC/Cubit.

// --- Состояния ---
class WeatherState {
  final String temperature;
  final String description;
  final bool isLoading;
  final String? error;
  final List<String> recentCities;
  final bool isCelsius;

  const WeatherState({
    this.temperature = '',
    this.description = '',
    this.isLoading = false,
    this.error,
    this.recentCities = const [],
    this.isCelsius = true,
  });

  // copyWith — иммутабельное обновление без кучи setState
  WeatherState copyWith({
    String? temperature,
    String? description,
    bool? isLoading,
    String? error,
    List<String>? recentCities,
    bool? isCelsius,
  }) {
    return WeatherState(
      temperature: temperature ?? this.temperature,
      description: description ?? this.description,
      isLoading: isLoading ?? this.isLoading,
      error: error,
      recentCities: recentCities ?? this.recentCities,
      isCelsius: isCelsius ?? this.isCelsius,
    );
  }
}

// --- Cubit: вся логика здесь, тестируется без UI ---
class WeatherCubit extends Cubit<WeatherState> {
  WeatherCubit() : super(const WeatherState());

  Future<void> fetchWeather(String city) async {
    emit(state.copyWith(isLoading: true, error: null));

    try {
      final response = await http.get(
        Uri.parse('https://api.weather.com/data?city=$city'),
      );
      final data = jsonDecode(response.body);

      // Обновляем кеш недавних городов
      final updatedCities = [...state.recentCities];
      if (!updatedCities.contains(city)) {
        updatedCities.add(city);
        if (updatedCities.length > 5) updatedCities.removeAt(0);
      }

      emit(state.copyWith(
        temperature: data['temp'].toString(),
        description: data['desc'],
        isLoading: false,
        recentCities: updatedCities,
      ));
    } catch (e) {
      emit(state.copyWith(isLoading: false, error: 'Ошибка: $e'));
    }
  }

  void toggleUnit() {
    if (state.temperature.isEmpty) return;

    final temp = double.parse(state.temperature);
    final converted = state.isCelsius
        ? (temp * 9 / 5 + 32).toStringAsFixed(1)
        : ((temp - 32) * 5 / 9).toStringAsFixed(1);

    emit(state.copyWith(
      temperature: converted,
      isCelsius: !state.isCelsius,
    ));
  }
}

// --- UI: только отображение, никакой логики ---
class WeatherScreen extends StatelessWidget {
  const WeatherScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => WeatherCubit(),
      child: const _WeatherView(),
    );
  }
}

class _WeatherView extends StatelessWidget {
  const _WeatherView();

  @override
  Widget build(BuildContext context) {
    final cubit = context.read<WeatherCubit>();
    final cityController = TextEditingController();

    return Scaffold(
      appBar: AppBar(title: const Text('Погода')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: BlocBuilder<WeatherCubit, WeatherState>(
          builder: (context, state) {
            return Column(
              children: [
                TextField(
                  controller: cityController,
                  decoration: const InputDecoration(labelText: 'Город'),
                ),
                ElevatedButton(
                  onPressed: state.isLoading
                      ? null
                      : () => cubit.fetchWeather(cityController.text),
                  child: state.isLoading
                      ? const CircularProgressIndicator()
                      : const Text('Показать погоду'),
                ),
                if (state.error != null)
                  Text(state.error!, style: const TextStyle(color: Colors.red)),
                if (state.temperature.isNotEmpty)
                  Column(
                    children: [
                      Text(
                        '${state.temperature}°${state.isCelsius ? "C" : "F"}',
                        style: const TextStyle(fontSize: 48),
                      ),
                      Text(state.description),
                      TextButton(
                        onPressed: cubit.toggleUnit,
                        child: Text(
                            'Переключить на ${state.isCelsius ? "°F" : "°C"}'),
                      ),
                    ],
                  ),
                if (state.recentCities.isNotEmpty) ...[
                  const Divider(),
                  const Text('Недавние города:'),
                  ...state.recentCities.map((c) => ListTile(
                        title: Text(c),
                        onTap: () => cubit.fetchWeather(c),
                      )),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
