import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:proxy_server/providers/proxy_provider.dart';
import 'package:proxy_server/screens/home_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ProxyApp());
}

class ProxyApp extends StatelessWidget {
  const ProxyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => AppProxyProvider())],
      child: MaterialApp(
        title: 'Local Proxy Server',
        debugShowCheckedModeBanner: false,
        themeMode: ThemeMode.dark,
        darkTheme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: const Color(0xFF0D0D0D),
          cardColor: const Color(0xFF1A1A1A),
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFF6366F1), // Indigo
            secondary: Color(0xFF10B981), // Emerald
            surface: Color(0xFF1A1A1A),
          ),
          useMaterial3: true,
        ),
        home: const HomeScreen(),
      ),
    );
  }
}
