# Messenger Mobile (Flutter + Android)

## Requirements
- Docker (for building without installing Flutter locally)
- OR Flutter SDK 3.22+ (for local development)
- Android Studio / adb (for installing on device)

## Quick build (Docker, no Flutter needed)

```bash
cd mobile

# Debug APK
bash build_android.sh

# Release APK
bash build_android.sh release

# Release + sign
bash build_android.sh release sign
```

APK will be in `mobile/dist/`

## Install on device

Enable USB debugging on Android device, connect via USB, then:

```bash
adb install dist/messenger-debug.apk
```

Or transfer APK to device and install manually.

## Local development (Flutter installed)

```bash
cd mobile
flutter pub get
flutter run          # run on connected device/emulator
flutter build apk    # build debug APK
```

## Project structure

```
mobile/
├── lib/
│   ├── core/
│   │   ├── theme/       # Light/dark theme
│   │   ├── services/    # API, SignalR hub
│   │   ├── models.dart  # Data models
│   │   └── router.dart  # Navigation
│   ├── features/
│   │   ├── auth/        # Login, Register
│   │   ├── chats/       # Chat list, Chat screen, widgets
│   │   └── profile/     # Profile editing
│   └── main.dart
├── android/             # Android-specific config
├── build_android.sh     # Auto-build script
└── pubspec.yaml
```

## Features
- Login / Register
- Chat list with online status, unread count
- Real-time messaging via SignalR
- Image sending (gallery picker)
- Emoji picker
- Profile editing with avatar upload
- Dark / Light theme toggle
- Last seen time
