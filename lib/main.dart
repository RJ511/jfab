import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'core/db_init.dart';
import 'core/theme.dart';
import 'data/providers/app_provider.dart';
import 'screens/home_screen.dart';
import 'screens/login_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await initDatabase();
  runApp(const JFABApp());
}

class JFABApp extends StatelessWidget {
  const JFABApp({super.key});

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create: (_) => AppProvider()..inicializar(),
      child: MaterialApp(
        title: 'JFAB — Ocorrências',
        theme: AppTheme.theme,
        debugShowCheckedModeBanner: false,
        home: const _AuthGate(),
      ),
    );
  }
}

class _AuthGate extends StatelessWidget {
  const _AuthGate();

  @override
  Widget build(BuildContext context) {
    final prov = context.watch<AppProvider>();
    if (prov.carregando) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return prov.autenticado ? const HomeScreen() : const LoginScreen();
  }
}
