import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:weather_meals/main.dart';

const method = MethodChannel('dev.fluttercommunity.plus/connectivity');
const events = EventChannel('dev.fluttercommunity.plus/connectivity_status');

void main() {
  late bool serverWorks;
  late List<Uri> requests;
  MockStreamHandlerEventSink? network;

  Future<http.Response> server(http.Request request) async {
    requests.add(request.url);
    if (!serverWorks) return http.Response('', 500);
    if (request.url.host == 'api.open-meteo.com') {
      return http.Response(
          jsonEncode({
            'current_weather': {'temperature': 21, 'windspeed': 7.5}
          }),
          200);
    }
    final name = request.url.queryParameters['s'];
    return http.Response(
        jsonEncode({
          'meals': name == 'nothing'
              ? null
              : [
                  {'strMeal': 'Tasty $name', 'strMealThumb': 'https://x.y/a.jpg'}
                ]
        }),
        200);
  }

  void appTest(String name, Future<void> Function(WidgetTester) body) {
    testWidgets(name, (tester) async {
      serverWorks = true;
      requests = [];
      final messenger = tester.binding.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(method, (_) async => ['wifi']);
      messenger.setMockStreamHandler(events,
          MockStreamHandler.inline(onListen: (_, sink) {
        network = sink;
      }));
      await http.runWithClient(() => body(tester), () => MockClient(server));
    });
  }

  appTest('shows a spinner, then the temperature', (tester) async {
    await tester.pumpWidget(const WeatherMealsApp());
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpAndSettle();
    expect(find.text('21.0 °C'), findsOneWidget);
    expect(requests.first.queryParameters['current_weather'], 'true');
  });

  appTest('shows an error and retries', (tester) async {
    serverWorks = false;
    await tester.pumpWidget(const WeatherMealsApp());
    await tester.pumpAndSettle();
    expect(find.text('Server error (500)'), findsOneWidget);

    serverWorks = true;
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    expect(find.text('21.0 °C'), findsOneWidget);
  });

  appTest('shows the banner only while offline', (tester) async {
    await tester.pumpWidget(const WeatherMealsApp());
    await tester.pumpAndSettle();
    expect(find.text('You are offline'), findsNothing);

    network!.success(['none']);
    await tester.pumpAndSettle();
    expect(find.text('You are offline'), findsOneWidget);

    network!.success(['wifi']);
    await tester.pumpAndSettle();
    expect(find.text('You are offline'), findsNothing);
  });

  appTest('searches for meals', (tester) async {
    await tester.pumpWidget(const WeatherMealsApp());
    await tester.tap(find.text('Meals'));
    await tester.pumpAndSettle();
    expect(find.text('Tasty chicken'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'beef pie');
    await tester.tap(find.byIcon(Icons.search));
    await tester.pumpAndSettle();
    expect(find.text('Tasty beef pie'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'nothing');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('No meals found'), findsOneWidget);
  });
}
