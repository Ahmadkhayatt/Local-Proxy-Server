import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import 'package:proxy_server/providers/proxy_provider.dart';

class LogTerminal extends StatefulWidget {
  final AppProxyProvider provider;

  const LogTerminal({super.key, required this.provider});

  @override
  State<LogTerminal> createState() => _LogTerminalState();
}

class _LogTerminalState extends State<LogTerminal> {
  final ScrollController _scrollController = ScrollController();

  @override
  void didUpdateWidget(covariant LogTerminal oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Auto-scroll to bottom on new logs
    if (widget.provider.logs.length > oldWidget.provider.logs.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.animateTo(
            _scrollController.position.maxScrollExtent,
            duration: const Duration(milliseconds: 200),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final logs = widget.provider.logs;

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFF1E1E1E),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white10),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Terminal Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: const BoxDecoration(
              color: Color(0xFF2D2D30),
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(12),
                topRight: Radius.circular(12),
              ),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    const Icon(Icons.terminal, size: 16, color: Colors.grey),
                    const SizedBox(width: 8),
                    Text(
                      'Terminal Output',
                      style: GoogleFonts.firaCode(
                        fontSize: 12,
                        color: Colors.grey[400],
                      ),
                    ),
                  ],
                ),
                IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 16,
                    color: Colors.grey,
                  ),
                  onPressed: widget.provider.clearLogs,
                  tooltip: 'Clear Logs',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                ),
              ],
            ),
          ),

          // Terminal Body
          Expanded(
            child: logs.isEmpty
                ? Center(
                    child: Text(
                      'No logs yet...',
                      style: GoogleFonts.firaCode(
                        color: Colors.grey[600],
                        fontSize: 13,
                      ),
                    ),
                  )
                : ListView.builder(
                    controller: _scrollController,
                    padding: const EdgeInsets.all(12),
                    itemCount: logs.length,
                    itemBuilder: (context, index) {
                      final log = logs[index];
                      // Choose color based on log type or message content implicitly
                      Color textColor = const Color(0xFFD4D4D4); // VSCode grey

                      if (log.message.startsWith('\[ERR')) {
                        textColor = const Color(0xFFF44747); // Error red
                      } else if (log.message.startsWith('\[CONN')) {
                        textColor = const Color(0xFF4EC9B0); // Teal
                      } else if (log.message.startsWith('\[DATA')) {
                        textColor = const Color(0xFFCE9178); // Orange/String
                      }

                      return Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Text(
                          log.toString(),
                          style: GoogleFonts.firaCode(
                            fontSize: 12,
                            color: textColor,
                            height: 1.4,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
