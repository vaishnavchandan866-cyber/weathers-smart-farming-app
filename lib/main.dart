import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:intl/intl.dart';

void main() {
  runApp(const SmartFarmingApp());
}

class SmartFarmingApp extends StatelessWidget {
  const SmartFarmingApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Farming',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.green),
        useMaterial3: true,
      ),
      home: const SmartFarmingHomePage(),
    );
  }
}

class SmartFarmingHomePage extends StatefulWidget {
  const SmartFarmingHomePage({super.key});

  @override
  State<SmartFarmingHomePage> createState() => _SmartFarmingHomePageState();
}

class _SmartFarmingHomePageState extends State<SmartFarmingHomePage> {
  final TextEditingController _cityController = TextEditingController(text: 'Nairobi');

  bool _isLoading = false;
  bool _rainAlertsEnabled = true;
  String? _errorMessage;

  CurrentWeather? _currentWeather;
  List<ForecastItem> _forecast = [];
  List<String> _cropSuggestions = [];

  // Replace with your key or pass from --dart-define=OPENWEATHER_API_KEY=xxxx
  static const String _fallbackApiKey = 'YOUR_OPENWEATHER_API_KEY';
  static const String _apiBaseUrl = 'https://api.openweathermap.org/data/2.5';

  String get _apiKey {
    const fromEnv = String.fromEnvironment('OPENWEATHER_API_KEY');
    if (fromEnv.isNotEmpty) return fromEnv;
    return _fallbackApiKey;
  }

  @override
  void initState() {
    super.initState();
    _fetchWeather();
  }

  @override
  void dispose() {
    _cityController.dispose();
    super.dispose();
  }

  Future<void> _fetchWeather() async {
    final city = _cityController.text.trim();

    if (city.isEmpty) {
      setState(() {
        _errorMessage = 'Please enter a location.';
      });
      return;
    }

    if (_apiKey == _fallbackApiKey) {
      setState(() {
        _errorMessage =
            'Please set your OpenWeather API key in code or with --dart-define=OPENWEATHER_API_KEY=...';
      });
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final currentUrl = Uri.parse('$_apiBaseUrl/weather?q=$city&appid=$_apiKey&units=metric');
      final forecastUrl = Uri.parse('$_apiBaseUrl/forecast?q=$city&appid=$_apiKey&units=metric');

      final responses = await Future.wait([
        http.get(currentUrl),
        http.get(forecastUrl),
      ]);

      final currentResponse = responses[0];
      final forecastResponse = responses[1];

      if (currentResponse.statusCode != 200) {
        throw Exception(_extractApiError(currentResponse.body));
      }

      if (forecastResponse.statusCode != 200) {
        throw Exception(_extractApiError(forecastResponse.body));
      }

      final currentData = jsonDecode(currentResponse.body) as Map<String, dynamic>;
      final forecastData = jsonDecode(forecastResponse.body) as Map<String, dynamic>;

      final current = CurrentWeather.fromJson(currentData);
      final allForecastItems = (forecastData['list'] as List)
          .map((item) => ForecastItem.fromJson(item as Map<String, dynamic>))
          .toList();

      final nextDays = _pickDailyMiddayForecasts(allForecastItems);
      final suggestions = _buildCropSuggestions(current, nextDays);

      setState(() {
        _currentWeather = current;
        _forecast = nextDays;
        _cropSuggestions = suggestions;
      });

      _showRainAlertIfNeeded(nextDays);
    } catch (e) {
      setState(() {
        _errorMessage = 'Unable to fetch weather: $e';
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  String _extractApiError(String body) {
    try {
      final data = jsonDecode(body) as Map<String, dynamic>;
      return data['message']?.toString() ?? 'Unknown API error';
    } catch (_) {
      return 'Unknown API error';
    }
  }

  List<ForecastItem> _pickDailyMiddayForecasts(List<ForecastItem> items) {
    // OpenWeather forecast is 3-hourly. This keeps one readable point per day.
    final byDate = <String, ForecastItem>{};

    for (final item in items) {
      final day = DateFormat('yyyy-MM-dd').format(item.dateTime);
      final current = byDate[day];

      if (current == null) {
        byDate[day] = item;
      } else {
        final currentDistance = (current.dateTime.hour - 12).abs();
        final newDistance = (item.dateTime.hour - 12).abs();
        if (newDistance < currentDistance) {
          byDate[day] = item;
        }
      }
    }

    final sorted = byDate.values.toList()..sort((a, b) => a.dateTime.compareTo(b.dateTime));
    return sorted.take(5).toList();
  }

  List<String> _buildCropSuggestions(CurrentWeather current, List<ForecastItem> forecast) {
    final avgTemp = forecast.isEmpty
        ? current.temperature
        : forecast.map((f) => f.temperature).reduce((a, b) => a + b) / forecast.length;

    final rainyDays = forecast.where((f) => f.rainMm > 0.5).length;
    final humid = current.humidity >= 70;

    final suggestions = <String>[];

    if (avgTemp >= 25 && rainyDays >= 2) {
      suggestions.add('Maize: warm temperatures and moderate rain are suitable.');
      suggestions.add('Rice: good option if your fields can retain water.');
    }

    if (avgTemp >= 18 && avgTemp <= 28 && !humid) {
      suggestions.add('Tomatoes: moderate temperature and controlled moisture are ideal.');
      suggestions.add('Beans: perform well in mild weather with balanced irrigation.');
    }

    if (avgTemp < 20) {
      suggestions.add('Potatoes: cooler conditions are favorable.');
      suggestions.add('Peas: thrive in relatively cool temperatures.');
    }

    if (rainyDays == 0) {
      suggestions.add('Millet: drought-tolerant crop for dry spells.');
      suggestions.add('Sorghum: reliable choice when rainfall is low.');
    }

    if (suggestions.isEmpty) {
      suggestions.add('Mixed vegetables: weather is moderate; focus on soil and irrigation management.');
    }

    return suggestions;
  }

  void _showRainAlertIfNeeded(List<ForecastItem> forecast) {
    if (!_rainAlertsEnabled || forecast.isEmpty) return;

    final rainSoon = forecast.any((item) => item.rainMm > 1.0);

    if (rainSoon && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Rain alert: Rain is expected in the next few days. Plan irrigation accordingly.'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('🌱 Smart Farming'),
        centerTitle: true,
      ),
      body: RefreshIndicator(
        onRefresh: _fetchWeather,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildLocationInputCard(),
            const SizedBox(height: 16),
            _buildRainAlertsCard(),
            const SizedBox(height: 16),
            if (_isLoading)
              const Center(child: Padding(padding: EdgeInsets.all(32), child: CircularProgressIndicator()))
            else if (_errorMessage != null)
              _buildErrorCard(_errorMessage!)
            else ...[
              if (_currentWeather != null) _buildCurrentWeatherCard(_currentWeather!),
              const SizedBox(height: 16),
              _buildForecastCard(),
              const SizedBox(height: 16),
              _buildCropSuggestionsCard(),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildLocationInputCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Farmer Location',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _cityController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _fetchWeather(),
              decoration: InputDecoration(
                labelText: 'Enter city or town',
                hintText: 'e.g., Nairobi, Pune, Kansas City',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                prefixIcon: const Icon(Icons.location_on_outlined),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _isLoading ? null : _fetchWeather,
                icon: const Icon(Icons.cloud_sync),
                label: const Text('Get Weather & Suggestions'),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRainAlertsCard() {
    return Card(
      child: SwitchListTile(
        title: const Text('Rain Alerts'),
        subtitle: const Text('Show in-app alerts when rain is expected.'),
        value: _rainAlertsEnabled,
        onChanged: (value) {
          setState(() => _rainAlertsEnabled = value);
          if (value) _showRainAlertIfNeeded(_forecast);
        },
        secondary: Icon(
          _rainAlertsEnabled ? Icons.notifications_active : Icons.notifications_off,
          color: _rainAlertsEnabled ? Colors.blue : Colors.grey,
        ),
      ),
    );
  }

  Widget _buildCurrentWeatherCard(CurrentWeather weather) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Current Weather', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                _infoChip('Temperature', '${weather.temperature.toStringAsFixed(1)}°C', Icons.thermostat),
                _infoChip('Condition', weather.condition, Icons.wb_cloudy_outlined),
                _infoChip('Humidity', '${weather.humidity}%', Icons.water_drop_outlined),
                _infoChip('Wind', '${weather.windSpeed.toStringAsFixed(1)} m/s', Icons.air),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildForecastCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('5-Day Forecast', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (_forecast.isEmpty)
              const Text('No forecast yet. Search for a location to begin.')
            else
              ..._forecast.map(
                (item) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.calendar_today_outlined),
                  title: Text(DateFormat('EEE, MMM d').format(item.dateTime)),
                  subtitle: Text(item.description),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('${item.temperature.toStringAsFixed(1)}°C'),
                      Text('🌧 ${item.rainMm.toStringAsFixed(1)} mm', style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCropSuggestionsCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Crop Suggestions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (_cropSuggestions.isEmpty)
              const Text('Crop tips will appear after loading weather data.')
            else
              ..._cropSuggestions.map(
                (suggestion) => Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('• ', style: TextStyle(fontSize: 18)),
                      Expanded(child: Text(suggestion)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorCard(String message) {
    return Card(
      color: Colors.red.shade50,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: Colors.red),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
      ),
    );
  }

  Widget _infoChip(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.green.shade100),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18),
          const SizedBox(width: 6),
          Text('$label: $value'),
        ],
      ),
    );
  }
}

class CurrentWeather {
  CurrentWeather({
    required this.temperature,
    required this.condition,
    required this.humidity,
    required this.windSpeed,
  });

  final double temperature;
  final String condition;
  final int humidity;
  final double windSpeed;

  factory CurrentWeather.fromJson(Map<String, dynamic> json) {
    final weatherList = json['weather'] as List<dynamic>;
    final main = json['main'] as Map<String, dynamic>;
    final wind = json['wind'] as Map<String, dynamic>;

    return CurrentWeather(
      temperature: (main['temp'] as num).toDouble(),
      condition: weatherList.first['main']?.toString() ?? 'Unknown',
      humidity: (main['humidity'] as num).toInt(),
      windSpeed: (wind['speed'] as num?)?.toDouble() ?? 0,
    );
  }
}

class ForecastItem {
  ForecastItem({
    required this.dateTime,
    required this.temperature,
    required this.description,
    required this.rainMm,
  });

  final DateTime dateTime;
  final double temperature;
  final String description;
  final double rainMm;

  factory ForecastItem.fromJson(Map<String, dynamic> json) {
    final main = json['main'] as Map<String, dynamic>;
    final weatherList = json['weather'] as List<dynamic>;

    final rainMap = json['rain'] as Map<String, dynamic>?;
    final rainMm = (rainMap?['3h'] as num?)?.toDouble() ?? 0;

    return ForecastItem(
      dateTime: DateTime.parse(json['dt_txt'].toString()),
      temperature: (main['temp'] as num).toDouble(),
      description: weatherList.first['description']?.toString() ?? 'No description',
      rainMm: rainMm,
    );
  }
}
