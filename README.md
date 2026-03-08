# Local Proxy Server for Android

A high-performance Flutter application that functions as a Local HTTP/HTTPS Proxy Server. The primary use case is to share an Android device's active VPN connection or mobile data to a PC via USB Tethering, bypassing standard hotspot limitations.

## Features

- **Core Proxy Server (Dart)**: A high-performance proxy server using purely `dart:io` that handles both HTTP requests and HTTPS tunnels (CONNECT method) with low latency.
- **Android Foreground Service (Kotlin)**: A native Android foreground service ensuring that the server continues running in the background without being killed by the Android OS.
- **Configurable Port**: Change your listening port seamlessly from the settings menu (default `8080`).
- **Live Terminal UI**: A beautiful log viewer inspired by VS Code, featuring real-time connection logging, smart truncated URLs, and categorized event colors. 
- **Low Latency Options**: Employs `tcpNoDelay` for snap-fast web browsing and minimal latency drops.

## Getting Started

### Prerequisites

- [Flutter SDK](https://flutter.dev/docs/get-started/install) installed
- An Android device or emulator with Developer Mode/USB Debugging enabled.

### Installation

1. Clone this repository.
2. Run `flutter pub get` to fetch dependencies.
3. Build the application for Android:
   ```bash
   flutter build apk
   ```
4. Install the generated APK on your Android device.

### Usage

1. Open the app on your Android device.
2. Ensure you have USB Tethering enabled. The app prominently displays your local IP address (e.g. `192.168.42.129`).
3. Press **START PROXY SERVER** to bind the proxy to your local networks.
4. On your PC, open your Network Settings -> Proxy.
5. Enter the App's **IP Address** and your configured **Port** (e.g., `8080`).
6. All traffic from your PC will now securely route through the configured Proxy Server on your phone.

Note: Since it is a foreground service, the proxy will remain alive reliably even if you switch apps!

## Technologies

- **Flutter / Dart**
- **Kotlin** (Android native MethodChannels and ForegroundServiceType).
- **Provider** (State Management)
- **SharedPreferences** (Persistent Data)
