import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:network_info_plus/network_info_plus.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:proxy_server/proxy/log_entry.dart';
import 'package:proxy_server/proxy/proxy_server.dart';

class AppProxyProvider extends ChangeNotifier {
  static const MethodChannel _channel = MethodChannel(
    'com.proxy_server/service',
  );

  final ProxyServer _proxyServer = ProxyServer();
  final NetworkInfo _networkInfo = NetworkInfo();

  bool _isRunning = false;
  String _localIp = 'Unknown';
  int _port = 8080;
  final List<LogEntry> _logs = [];

  // Stream subscription for proxy logs
  StreamSubscription<LogEntry>? _logSub;

  bool get isRunning => _isRunning;
  String get localIp => _localIp;
  int get port => _port;
  List<LogEntry> get logs => List.unmodifiable(_logs);

  AppProxyProvider() {
    _init();
  }

  Future<void> _init() async {
    final prefs = await SharedPreferences.getInstance();
    _port = prefs.getInt('proxy_port') ?? 8080;
    notifyListeners();

    await _initNetworkInfo();
    await _checkServiceStatus();
  }

  Future<void> setPort(int newPort) async {
    if (_isRunning) return; // Cannot change port while running
    if (newPort < 1024 || newPort > 65535) return;

    _port = newPort;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('proxy_port', newPort);
  }

  @override
  void dispose() {
    _logSub?.cancel();
    super.dispose();
  }

  Future<void> _initNetworkInfo() async {
    try {
      final wifiIp = await _networkInfo.getWifiIP();
      if (wifiIp != null && wifiIp.isNotEmpty) {
        _localIp = wifiIp;
      }

      // Fallback: If network_info_plus only gets Wi-Fi IP but the device is on cellular/USB,
      // in Dart we can read all interfaces.
      for (var interface in await NetworkInterface.list()) {
        for (var addr in interface.addresses) {
          // Look for IPv4 non-loopback
          if (addr.type.name == 'IPv4' && !addr.isLoopback) {
            // Often "rndis0", "wlan0", "tun0"
            if (interface.name.contains('rndis') ||
                interface.name.contains('usb')) {
              _localIp = addr.address; // Prefer USB tethering IP
              break;
            }
          }
        }
      }
      notifyListeners();
    } catch (e) {
      _addLog(
        LogEntry(
          timestamp: DateTime.now(),
          type: LogType.error,
          message: 'Failed to get network IP: $e',
        ),
      );
    }
  }

  Future<void> _checkServiceStatus() async {
    try {
      final bool running = await _channel.invokeMethod('isServiceRunning');
      _isRunning = running;
      if (running && !_proxyServer.isRunning) {
        // App was opened while the native service is running (e.g. from background)
        // We ensure Dart server is listening
        _startDartProxy();
      }
      notifyListeners();
    } on PlatformException catch (e) {
      _addLog(
        LogEntry(
          timestamp: DateTime.now(),
          type: LogType.error,
          message: 'Platform check error: ${e.message}',
        ),
      );
    }
  }

  Future<void> toggleProxy() async {
    if (_isRunning) {
      await stopProxy();
    } else {
      await startProxy();
    }
  }

  Future<void> startProxy() async {
    if (_isRunning) return;

    // 1. Start Native Foreground Service
    try {
      await _channel.invokeMethod('startService', {'port': _port});
    } on PlatformException catch (e) {
      final msg = 'Failed to start foreground service: ${e.message}';
      _addLog(
        LogEntry(timestamp: DateTime.now(), type: LogType.error, message: msg),
      );
      throw Exception(msg);
    }

    // 2. Start Dart Proxy Server
    try {
      await _startDartProxy();
      _isRunning = true;
      _initNetworkInfo(); // Refresh IP just in case
      notifyListeners();
    } catch (e) {
      final msg = 'Dart proxy startup error: $e';
      _addLog(
        LogEntry(timestamp: DateTime.now(), type: LogType.error, message: msg),
      );
      // Attempt to kill service if dart proxy failed
      await _channel.invokeMethod('stopService');
      throw Exception(msg);
    }
  }

  Future<void> _startDartProxy() async {
    await _proxyServer.start(port: _port);
    _logSub?.cancel();
    _logSub = _proxyServer.logStream.listen((log) {
      _addLog(log);
    });
  }

  Future<void> stopProxy() async {
    if (!_isRunning) return;

    // 1. Stop Native Foreground Service
    try {
      await _channel.invokeMethod('stopService');
    } on PlatformException catch (e) {
      _addLog(
        LogEntry(
          timestamp: DateTime.now(),
          type: LogType.error,
          message: 'Failed to stop foreground service: ${e.message}',
        ),
      );
    }

    // 2. Stop Dart Proxy
    await _proxyServer.stop();
    _logSub?.cancel();

    _isRunning = false;
    notifyListeners();
  }

  void _addLog(LogEntry log) {
    // Keep max 500 lines to prevent memory explosion
    if (_logs.length >= 500) {
      _logs.removeAt(0);
    }
    _logs.add(log);
    notifyListeners();
  }

  void clearLogs() {
    _logs.clear();
    notifyListeners();
  }
}
