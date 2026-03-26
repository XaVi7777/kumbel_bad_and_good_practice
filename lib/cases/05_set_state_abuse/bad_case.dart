import 'package:flutter/material.dart';
import 'dart:convert';
import 'package:http/http.dart' as http;

class WeatherScreen extends StatefulWidget {
  @override
  State<WeatherScreen> createState() => _WeatherScreenState();
}

class _WeatherScreenState extends State<WeatherScreen> {
  String city = '';
  String temperature = '';
  String description = '';
  String iconUrl = '';
  bool isLoading = false;
  String errorMessage = '';
  List<String> recentCities = [];
  bool isCelsius = true;

  Future<void> _fetchWeather() async {
    setState(() {
      isLoading = true;
      errorMessage = '';
    });

    try {
      final response = await http.get(
        Uri.parse('https://api.weather.com/data?city=$city'),
      );

      final data = jsonDecode(response.body);

      setState(() {
        temperature = data['temp'].toString();
        description = data['desc'];
        iconUrl = data['icon'];
        isLoading = false;
      });

      if (!recentCities.contains(city)) {
        setState(() {
          recentCities.add(city);
          if (recentCities.length > 5) {
            recentCities.removeAt(0);
          }
        });
      }
    } catch (e) {
      setState(() {
        errorMessage = 'Ошибка: $e';
        isLoading = false;
      });
    }
  }

  void _toggleUnit() {
    setState(() {
      isCelsius = !isCelsius;
      if (temperature.isNotEmpty) {
        double temp = double.parse(temperature);
        if (isCelsius) {
          temperature = ((temp - 32) * 5 / 9).toStringAsFixed(1);
        } else {
          temperature = (temp * 9 / 5 + 32).toStringAsFixed(1);
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('Погода')),
      body: Padding(
        padding: EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(
              onChanged: (v) => setState(() => city = v),
              decoration: InputDecoration(labelText: 'Город'),
            ),
            ElevatedButton(
              onPressed: isLoading ? null : _fetchWeather,
              child: isLoading ? CircularProgressIndicator() : Text('Показать погоду'),
            ),
            if (errorMessage.isNotEmpty)
              Text(errorMessage, style: TextStyle(color: Colors.red)),
            if (temperature.isNotEmpty)
              Column(
                children: [
                  Text('$temperature°${isCelsius ? "C" : "F"}',
                      style: TextStyle(fontSize: 48)),
                  Text(description),
                  TextButton(
                    onPressed: _toggleUnit,
                    child: Text('Переключить на ${isCelsius ? "°F" : "°C"}'),
                  ),
                ],
              ),
            if (recentCities.isNotEmpty) ...[
              Divider(),
              Text('Недавние города:'),
              ...recentCities.map((c) => ListTile(
                    title: Text(c),
                    onTap: () {
                      setState(() => city = c);
                      _fetchWeather();
                    },
                  )),
            ],
          ],
        ),
      ),
    );
  }
}
