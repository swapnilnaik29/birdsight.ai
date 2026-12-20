# birdsight.ai — Flutter Mobile App

Winter birdwatching companion built with Flutter, Dart, and Riverpod. Visual design tokens follow `birdsight_ai_ui_design_philosophy.pdf` v1.1 (Deep Fjord, Glacier, Frost, Arctic Teal, Manrope + Inter, 8 px rhythm, 20–24 px corners, reduced-motion aware).

## Setup & Run

```bash
cd app
flutter pub get
```

Run on a physical phone connected to the same Wi-Fi/LAN as your backend machine:

```bash
flutter run --dart-define=API_BASE_URL=http://<YOUR-LAN-IP>:8000
```

You can also change the backend URL directly inside the app from the **Log In / Sign Up** screen or **Profile → Local Backend URL**.

## Checks & Tests

```bash
flutter analyze
flutter test
```
