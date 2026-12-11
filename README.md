# amanjtv

A new Flutter project.

## Getting Started

This project is a starting point for a Flutter application.

A few resources to get you started if this is your first Flutter project:

- [Learn Flutter](https://docs.flutter.dev/get-started/learn-flutter)
- [Write your first Flutter app](https://docs.flutter.dev/get-started/codelab)
- [Flutter learning resources](https://docs.flutter.dev/reference/learning-resources)

For help getting started with Flutter development, view the
[online documentation](https://docs.flutter.dev/), which offers tutorials,
samples, guidance on mobile development, and a full API reference.
# ip_tv

# 1. دروستکردنی keystore بۆ ئیمزاکردن
keytool -genkey -v -keystore kurd-tv.jks -keyalg RSA -keysize 2048 \
  -validity 10000 -alias kurdtv

# 2. Build APK بۆ TV (universal)
flutter build apk --release --split-per-abi

# یان بۆ TV بە تایبەتی
flutter build apk --release