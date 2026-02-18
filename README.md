# Smart Farming Flutter App

A beginner-friendly Flutter mobile app for farmers that provides:

- Weather forecast using OpenWeather API
- Farmer location input
- Crop suggestions based on weather
- Rain alerts (in-app notifications)
- Clean modern UI (Material 3)

## 1) Prerequisites

- Flutter SDK installed
- OpenWeather API key from: https://openweathermap.org/api

## 2) Setup

```bash
flutter pub get
```

## 3) Run with your API key

Use `--dart-define` so you don't hardcode secrets:

```bash
flutter run --dart-define=OPENWEATHER_API_KEY=your_api_key_here
```

> You can also place your key in `lib/main.dart` by replacing `YOUR_OPENWEATHER_API_KEY`, but `--dart-define` is recommended.

## 4) How it works

- User enters a city/town.
- App calls OpenWeather Current Weather + 5-day/3-hour forecast APIs.
- Forecast is summarized into one readable entry per day.
- Rule-based crop recommendations are generated from:
  - average temperature
  - humidity
  - rainy day count
- If rain is predicted and rain alerts are enabled, a SnackBar alert is shown.

## Beginner Notes

- Main code is in `lib/main.dart` for easier learning.
- Models (`CurrentWeather`, `ForecastItem`) are simple classes near the bottom of the file.
- UI is built from small helper widgets like `_buildForecastCard()` and `_buildCropSuggestionsCard()`.

## Future Improvements

- Add GPS-based location
- Add proper local push notifications (background scheduling)
- Save favorite farm locations
- Add local language support
