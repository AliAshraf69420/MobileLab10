import 'dart:async';
import 'dart:convert';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:http/http.dart' as http;

class Weather {
  final double temperature;
  final double windSpeed;

  Weather({required this.temperature, required this.windSpeed});

  factory Weather.fromJson(Map<String, dynamic> json) {
    // The API may send a whole number, so read a num and convert it
    return Weather(
      temperature: (json['temperature'] as num).toDouble(),
      windSpeed: (json['windspeed'] as num).toDouble(),
    );
  }
}

class Meal {
  final String name;
  final String image;

  Meal({required this.name, required this.image});

  factory Meal.fromJson(Map<String, dynamic> json) {
    return Meal(name: json['strMeal'], image: json['strMealThumb'] ?? '');
  }
}

// Sends a GET request and returns the decoded JSON.
Future<Map<String, dynamic>> getJson(Uri url) async {
  final res = await http.get(url).timeout(const Duration(seconds: 15));
  if (res.statusCode != 200) throw 'Server error (${res.statusCode})';
  return jsonDecode(res.body);
}

Future<Weather> getWeather(double latitude, double longitude) async {
  final data = await getJson(Uri.https('api.open-meteo.com', '/v1/forecast', {
    'latitude': '$latitude',
    'longitude': '$longitude',
    'current_weather': 'true',
  }));
  return Weather.fromJson(data['current_weather']);
}

Future<List<Meal>> getMeals(String name) async {
  // Uri.https also encodes spaces and symbols in the name
  final data = await getJson(
      Uri.https('www.themealdb.com', '/api/json/v1/1/search.php', {'s': name}));
  // "meals" is null when nothing matches
  final List<dynamic> meals = data['meals'] ?? [];
  return meals.map((m) => Meal.fromJson(m)).toList();
}

bool hasConnection(List<ConnectivityResult> result) {
  return !result.contains(ConnectivityResult.none);
}

String errorMessage(Object? error) {
  if (error is String) return error;
  if (error is TimeoutException) return 'The server took too long to reply';
  if (error is http.ClientException) return 'Could not reach the server';
  return 'Something went wrong';
}
