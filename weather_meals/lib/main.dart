import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';

import 'api.dart';

void main() => runApp(const WeatherMealsApp());

class WeatherMealsApp extends StatelessWidget {
  const WeatherMealsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo),
      home: const HomeScreen(),
    );
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  int tab = 0;
  bool online = true;
  StreamSubscription<List<ConnectivityResult>>? subscription;

  @override
  void initState() {
    super.initState();
    // Check once at the start, then listen for changes
    Connectivity().checkConnectivity().then(updateOnline);
    subscription = Connectivity().onConnectivityChanged.listen(updateOnline);
  }

  @override
  void dispose() {
    subscription?.cancel();
    super.dispose();
  }

  void updateOnline(List<ConnectivityResult> result) {
    if (mounted) setState(() => online = hasConnection(result));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tab == 0 ? 'Weather' : 'Meals')),
      body: Column(
        children: [
          // 3. Shown only while there is no connection
          if (!online)
            Container(
              width: double.infinity,
              color: Colors.red,
              padding: const EdgeInsets.all(8),
              child: const Text(
                'You are offline',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white),
              ),
            ),
          Expanded(
            child: IndexedStack(
              index: tab,
              children: const [WeatherTab(), MealsTab()],
            ),
          ),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: tab,
        onDestinationSelected: (i) => setState(() => tab = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.wb_sunny), label: 'Weather'),
          NavigationDestination(icon: Icon(Icons.restaurant), label: 'Meals'),
        ],
      ),
    );
  }
}

// 2. Spinner while loading, error message with a Retry button, or the data
class RequestView<T> extends StatelessWidget {
  final Future<T> future;
  final VoidCallback onRetry;
  final Widget Function(T data) builder;

  const RequestView({
    super.key,
    required this.future,
    required this.onRetry,
    required this.builder,
  });

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(errorMessage(snapshot.error)),
                const SizedBox(height: 12),
                ElevatedButton(onPressed: onRetry, child: const Text('Retry')),
              ],
            ),
          );
        }
        return builder(snapshot.data as T);
      },
    );
  }
}

// 1. Current temperature in Cairo
class WeatherTab extends StatefulWidget {
  const WeatherTab({super.key});

  @override
  State<WeatherTab> createState() => _WeatherTabState();
}

class _WeatherTabState extends State<WeatherTab> {
  static const latitude = 30.0444;
  static const longitude = 31.2357;

  // Stored in a variable so a redraw does not call the API again
  Future<Weather> future = getWeather(latitude, longitude);

  void load() {
    setState(() {
      future = getWeather(latitude, longitude);
    });
  }

  @override
  Widget build(BuildContext context) {
    return RequestView<Weather>(
      future: future,
      onRetry: load,
      builder: (weather) => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Cairo', style: TextStyle(fontSize: 24)),
            Text(
              '${weather.temperature} °C',
              style: const TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
            ),
            Text('Wind: ${weather.windSpeed} km/h'),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: load,
              icon: const Icon(Icons.refresh),
              label: const Text('Refresh'),
            ),
          ],
        ),
      ),
    );
  }
}

// 4. Meals with a search field
class MealsTab extends StatefulWidget {
  const MealsTab({super.key});

  @override
  State<MealsTab> createState() => _MealsTabState();
}

class _MealsTabState extends State<MealsTab> {
  final controller = TextEditingController(text: 'chicken');
  late Future<List<Meal>> future = getMeals(controller.text);

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void search() {
    setState(() {
      future = getMeals(controller.text.trim());
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.all(16),
          child: TextField(
            controller: controller,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => search(),
            decoration: InputDecoration(
              labelText: 'Meal name',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                onPressed: search,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
        ),
        Expanded(
          child: RequestView<List<Meal>>(
            future: future,
            onRetry: search,
            builder: (meals) => meals.isEmpty
                ? const Center(child: Text('No meals found'))
                : ListView.builder(
                    itemCount: meals.length,
                    itemBuilder: (_, i) => mealRow(meals[i]),
                  ),
          ),
        ),
      ],
    );
  }

  // 5. Bonus: the meal's picture
  Widget mealRow(Meal meal) {
    return ListTile(
      leading: Image.network(
        meal.image,
        width: 56,
        height: 56,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const SizedBox(
          width: 56,
          height: 56,
          child: Icon(Icons.broken_image),
        ),
      ),
      title: Text(meal.name),
    );
  }
}
