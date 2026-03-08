import 'dart:async';
import 'dart:io';

import 'package:proxy_server/proxy/log_entry.dart';

/// Core Proxy Server logic using purely `dart:io`.
///
/// Supports basic HTTP forwarding and HTTPS tunneling via the CONNECT method.
class ProxyServer {
  ServerSocket? _serverSocket;
  final StreamController<LogEntry> _logStreamController =
      StreamController<LogEntry>.broadcast();

  /// Stream of log events for the UI.
  Stream<LogEntry> get logStream => _logStreamController.stream;

  bool get isRunning => _serverSocket != null;
  int? get port => _serverSocket?.port;

  /// Starts the proxy server.
  Future<void> start({int port = 8080}) async {
    if (isRunning) return;

    try {
      // Bind to all interfaces to accept connections from USB tethering
      _serverSocket = await ServerSocket.bind('0.0.0.0', port);
      _log(LogType.info, 'Proxy server started on port ${_serverSocket!.port}');

      _serverSocket!.listen(
        _handleClientConnection,
        onError: (e) {
          _log(LogType.error, 'Server socket error: $e');
          stop();
        },
        onDone: () => stop(),
      );
    } catch (e) {
      _log(LogType.error, 'Failed to start proxy: $e');
      rethrow;
    }
  }

  /// Stops the proxy server and drops all connections.
  Future<void> stop() async {
    if (!isRunning) return;

    _log(LogType.info, 'Stopping proxy server...');
    await _serverSocket?.close();
    _serverSocket = null;
    _log(LogType.info, 'Proxy server stopped.');
  }

  void _log(LogType type, String message, {int bytes = 0}) {
    if (!_logStreamController.isClosed) {
      _logStreamController.add(
        LogEntry(
          timestamp: DateTime.now(),
          type: type,
          message: message,
          bytesTransferred: bytes,
        ),
      );
    }
    // Also print to standard console for debugging
    print('[$type] $message');
  }

  /// Handles a new incoming TCP connection from a client.
  Future<void> _handleClientConnection(Socket clientSocket) async {
    final clientAddress = clientSocket.remoteAddress.address;

    try {
      clientSocket.setOption(SocketOption.tcpNoDelay, true);
    } catch (_) {}

    final buffer = <int>[];
    bool headersParsed = false;
    StreamSubscription<List<int>>? clientSub;

    // Listen once to the socket stream to prevent "stream already listened" errors.
    clientSub = clientSocket.listen(
      (data) async {
        if (headersParsed) return;

        buffer.addAll(data);
        final endOfHeaders = _findHeaderEnd(buffer);

        if (endOfHeaders != -1) {
          clientSub?.pause();
          headersParsed = true;

          final headerData = buffer.sublist(0, endOfHeaders);
          final leftover = buffer.sublist(endOfHeaders);

          try {
            final headerStr = String.fromCharCodes(headerData);
            await _processRequest(
              clientSocket,
              clientSub!,
              headerStr,
              leftover,
              clientAddress,
            );
          } catch (e) {
            _log(
              LogType.error,
              'Error processing request from $clientAddress: $e',
            );
            _closeSockets(clientSocket, null);
          }
        } else if (buffer.length > 8192) {
          _log(LogType.warning, 'Headers too large from $clientAddress');
          clientSub?.cancel();
          _closeSockets(clientSocket, null);
        }
      },
      onError: (e) {
        _log(LogType.error, 'Client socket error $clientAddress: $e');
        _closeSockets(clientSocket, null);
      },
      onDone: () => _closeSockets(clientSocket, null),
    );
  }

  Future<void> _processRequest(
    Socket clientSocket,
    StreamSubscription<List<int>> clientSub,
    String headerStr,
    List<int> leftover,
    String clientAddr,
  ) async {
    final lines = headerStr.split('\r\n');
    if (lines.isEmpty) return;

    final requestLine = lines.first;
    final parts = requestLine.split(' ');

    if (parts.length < 3) {
      _log(
        LogType.warning,
        'Malformed request line: $requestLine from $clientAddr',
      );
      _closeSockets(clientSocket, null);
      return;
    }

    final method = parts[0];
    final urlStr = parts[1];

    if (method.toUpperCase() == 'CONNECT') {
      // HTTPS Tunneling
      await _handleHttpsConnect(
        clientSocket,
        clientSub,
        urlStr,
        leftover,
        clientAddr,
      );
    } else {
      // Standard HTTP Forwarding
      await _handleHttpForward(
        clientSocket,
        clientSub,
        headerStr,
        lines,
        leftover,
        clientAddr,
      );
    }
  }

  int _findHeaderEnd(List<int> buffer) {
    for (int i = 0; i < buffer.length - 3; i++) {
      if (buffer[i] == 13 &&
          buffer[i + 1] == 10 &&
          buffer[i + 2] == 13 &&
          buffer[i + 3] == 10) {
        return i + 4;
      }
    }
    return -1;
  }

  /// Handles HTTPS traffic by establishing a TCP tunnel.
  Future<void> _handleHttpsConnect(
    Socket clientSocket,
    StreamSubscription<List<int>> clientSub,
    String urlStr,
    List<int> leftover,
    String clientAddr,
  ) async {
    // urlStr is typically 'host:port'
    final uriParts = urlStr.split(':');
    final host = uriParts[0];
    final port = uriParts.length > 1 ? int.tryParse(uriParts[1]) ?? 443 : 443;

    _log(LogType.connection, 'CONNECT $host:$port from $clientAddr');

    try {
      // 1. Connect to the target server
      final targetSocket = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 10),
      );
      try {
        targetSocket.setOption(SocketOption.tcpNoDelay, true);
      } catch (_) {}

      // 2. Respond to the client that the tunnel is established
      clientSocket.write('HTTP/1.1 200 Connection Established\r\n\r\n');

      if (leftover.isNotEmpty) {
        targetSocket.add(leftover);
      }

      // 3. Blindly pipe data in both directions using existing subscription
      _pipeExistingSocks(clientSocket, clientSub, targetSocket, 'Up ($host)');
      _pipeSocks(targetSocket, clientSocket, 'Down ($host)');
    } catch (e) {
      _log(LogType.error, 'Failed to connect to $host:$port : $e');
      try {
        clientSocket.write('HTTP/1.1 502 Bad Gateway\r\n\r\n');
      } catch (_) {}
      _closeSockets(clientSocket, null);
    }
  }

  /// Handles standard HTTP proxy requests.
  Future<void> _handleHttpForward(
    Socket clientSocket,
    StreamSubscription<List<int>> clientSub,
    String headerStr,
    List<String> lines,
    List<int> leftover,
    String clientAddr,
  ) async {
    final requestLine = lines.first;
    final parts = requestLine.split(' ');
    final method = parts[0];
    final urlStr = parts[1];

    // HTTP transparent proxies usually receive the full absolute URL
    // e.g., GET http://example.com/path HTTP/1.1
    Uri? targetUri;
    try {
      targetUri = Uri.parse(urlStr);
    } catch (_) {
      _log(LogType.warning, 'Invalid URL in standard HTTP request: $urlStr');
      _closeSockets(clientSocket, null);
      return;
    }

    final host = targetUri.host;
    final port = targetUri.hasPort ? targetUri.port : 80;

    if (host.isEmpty) {
      _log(LogType.warning, 'Empty host target in HTTP request');
      _closeSockets(clientSocket, null);
      return;
    }

    String displayPath = targetUri.path;
    if (displayPath.length > 40) {
      displayPath = '${displayPath.substring(0, 37)}...';
    }

    _log(LogType.connection, 'HTTP $method $host$displayPath from $clientAddr');

    try {
      final targetSocket = await Socket.connect(
        host,
        port,
        timeout: const Duration(seconds: 10),
      );
      try {
        targetSocket.setOption(SocketOption.tcpNoDelay, true);
      } catch (_) {}

      // Reconstruct the request to send to the target
      final relativePath =
          (targetUri.hasQuery
                  ? '${targetUri.path}?${targetUri.query}'
                  : targetUri.path)
              .isEmpty
          ? '/'
          : targetUri.path;
      final newRequestLine = '$method $relativePath HTTP/1.1\r\n';

      targetSocket.write(newRequestLine);

      // Send the rest of the headers
      for (int i = 1; i < lines.length; i++) {
        final line = lines[i];
        if (line.isEmpty) continue; // Skip empty lines between headers

        // Optionally Strip Proxy-Connection header
        if (line.toLowerCase().startsWith('proxy-connection:')) {
          targetSocket.write('Connection: close\r\n');
          continue;
        }

        targetSocket.write('$line\r\n');
      }
      targetSocket.write('\r\n'); // End of headers

      if (leftover.isNotEmpty) {
        targetSocket.add(leftover);
      }

      // Pipe the bodies if any (like POST data)
      _pipeExistingSocks(
        clientSocket,
        clientSub,
        targetSocket,
        'Up HTTP ($host)',
      );
      _pipeSocks(targetSocket, clientSocket, 'Down HTTP ($host)');
    } catch (e) {
      _log(LogType.error, 'Failed to forward HTTP to $host: $e');
      try {
        clientSocket.write('HTTP/1.1 502 Bad Gateway\r\n\r\n');
      } catch (_) {}
      _closeSockets(clientSocket, null);
    }
  }

  void _pipeExistingSocks(
    Socket source,
    StreamSubscription<List<int>> sourceSub,
    Socket destination,
    String label,
  ) {
    int bytesCount = 0;

    sourceSub.onData((data) {
      bytesCount += data.length;
      try {
        destination.add(data);
      } catch (e) {
        // Destination closed
      }
    });

    sourceSub.onError((e) {
      _log(LogType.error, 'Pipe error $label: $e');
      _closeSockets(source, destination);
    });

    sourceSub.onDone(() {
      if (bytesCount > 0) {
        _log(LogType.data, 'Closed $label', bytes: bytesCount);
      }
      _closeSockets(source, destination);
    });

    sourceSub.resume();
  }

  /// Bidirectional piping of unparsed TCP data with logging of byte counts for new streams.
  void _pipeSocks(Socket source, Socket destination, String label) {
    int bytesCount = 0;
    source.listen(
      (data) {
        bytesCount += data.length;
        try {
          destination.add(data);
        } catch (e) {
          // Socket might be closed on the other end
        }
      },
      onError: (e) {
        _log(LogType.error, 'Pipe error $label: $e');
        _closeSockets(source, destination);
      },
      onDone: () {
        if (bytesCount > 0) {
          _log(LogType.data, 'Closed $label', bytes: bytesCount);
        }
        _closeSockets(source, destination);
      },
      cancelOnError: true,
    );
  }

  void _closeSockets(Socket? a, Socket? b) {
    try {
      a?.destroy();
    } catch (_) {}
    try {
      b?.destroy();
    } catch (_) {}
  }
}
