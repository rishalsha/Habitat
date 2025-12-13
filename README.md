# Habitat

Smart-home control dashboard built with Flutter. Habitat talks directly to Tasmota-flashed devices over HTTP so you can toggle relays (fan, lights, gate light, etc.) on your local network from a single app.

## Features

- Discoverable default rooms (Room, Hall) with sample IPs and relays to get started quickly
- Toggle any configured relay with optimistic UI and instant refresh
- Manual refresh plus pull-to-refresh to re-read device states
- Device manager to add/edit/delete devices and their relays (stored locally with shared_preferences)
- Simple dark UI with status icons and loading spinners

## Prerequisites

- Flutter 3.19+ (Dart 3.9+)
- Devices running [Tasmota](https://tasmota.github.io/) reachable on your LAN
- Each device exposes HTTP commands at `http://<device-ip>/cm?cmnd=Power<N>`

## Run the app

```bash
flutter pub get
flutter run
```

## Configure devices

1. Launch the app and tap the gear icon in the top bar.
2. Add a device with a friendly name, its IP address, and one or more relays. Use the relay index that matches your Tasmota `Power1`, `Power2`, etc.
3. Save and return; the app will fetch current states and render the controls.

### Default data

On first launch, Habitat seeds two sample devices:

- Room at `192.168.1.200` with relays: Fan (1), Light (2), Tube (3)
- Hall at `192.168.1.85` with relays: Fan (1), Light (2), Gate Light (3), Tube Light (4)

You can edit or delete these from the settings screen. Configuration is stored locally via `shared_preferences` under the `devices` key.

## Build

- Android: `flutter build apk` or `flutter build appbundle`
- iOS: `flutter build ios` (requires Xcode setup)
- Web/Desktop: `flutter build web` or platform-specific desktop builds if enabled

## Troubleshooting

- Toggle/refresh fails: verify the device IP is reachable from your phone/host and Tasmota HTTP is enabled.
- Slow responses: Habitat uses a 3s timeout per call; reduce network latency or ensure devices are online.
- State out of sync after a failed toggle: pull-to-refresh or tap the refresh icon in the app bar to re-fetch.

## Project structure (high level)

- `lib/main.dart` – UI, device cards, network calls to fetch/toggle relay states
- `lib/models.dart` – `Device` and `Relay` models, JSON helpers, default seed data
- `lib/settings_screen.dart` – device/relay CRUD UI persisted with `shared_preferences`

## License

MIT
