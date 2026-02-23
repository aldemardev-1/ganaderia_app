import 'package:flutter/material.dart';
import 'package:ganaderia_app/features/farms/screens/home_screen.dart';
import 'package:ganaderia_app/features/farms/screens/main_screen.dart';
import 'package:provider/provider.dart';
import '/features/auth/providers/auth_provider.dart';
import '/features/auth/screens/login_screen.dart';

void main() {
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [ChangeNotifierProvider(create: (_) => AuthProvider())],
      child: MaterialApp(
        title: 'Ganadería SaaS',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(primarySwatch: Colors.green, useMaterial3: true),
        home: const AuthWrapper(),
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    // 🚀 Escuchamos todo el proveedor, no solo el status
    final authProvider = context.watch<AuthProvider>();

    if (authProvider.status == AuthStatus.checking) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator(color: Colors.green)),
      );
    } else if (authProvider.status == AuthStatus.authenticated) {
      // 🚀 ¡AQUÍ ESTÁ LA MAGIA!
      // Ya no mostramos un texto feo, le pasamos la finca real al Dashboard
      if (authProvider.currentFarm != null) {
        return MainScreen(farm: authProvider.currentFarm!);
      } else {
        // Por si ocurre un error extrañísimo y no hay finca
        return const Scaffold(body: Center(child: Text("Error: Sin finca")));
      }
    } else {
      return const LoginScreen();
    }
  }
}
