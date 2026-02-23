import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../providers/auth_provider.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailCtrl = TextEditingController();
  final _passCtrl = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);

    return Scaffold(
      // CAMBIO 1: Usamos 'Center' para que todo el bloque quede en la mitad vertical y horizontal
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // CAMBIO 2: Reemplazamos el FaIcon por una imagen de red bonita
                Image.network(
                  'https://cdn-icons-png.flaticon.com/512/1998/1998610.png',
                  height: 120, // Un poco más grande
                  color: Colors.green, // Le damos el color verde de la app
                ),
                const SizedBox(height: 24),
                const Text(
                  'Ganadería App',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 40),

                // Campo Email (Igual que antes)
                TextFormField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Correo Electrónico',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.email),
                  ),
                  keyboardType: TextInputType.emailAddress,
                  validator: (v) => v!.contains('@') ? null : 'Email inválido',
                ),
                const SizedBox(height: 16),

                // Campo Password (Igual que antes)
                TextFormField(
                  controller: _passCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Contraseña',
                    border: OutlineInputBorder(),
                    prefixIcon: Icon(Icons.lock),
                  ),
                  obscureText: true,
                  validator: (v) => v!.length > 2 ? null : 'Muy corta',
                ),
                const SizedBox(height: 24),

                // Mensaje de Error (Igual que antes)
                if (authProvider.errorMessage != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 16),
                    child: Text(
                      authProvider.errorMessage!,
                      style: const TextStyle(color: Colors.red),
                      textAlign: TextAlign.center,
                    ),
                  ),

                // Botón Login (Igual que antes)
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    backgroundColor: Colors.green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        12,
                      ), // Bordes más redondeados
                    ),
                  ),
                  onPressed:
                      authProvider.status == AuthStatus.checking
                          ? null
                          : () {
                            if (_formKey.currentState!.validate()) {
                              authProvider.login(
                                _emailCtrl.text.trim(),
                                _passCtrl.text.trim(),
                              );
                            }
                          },
                  child:
                      authProvider.status == AuthStatus.checking
                          ? const CircularProgressIndicator(color: Colors.white)
                          : const Text(
                            'INGRESAR',
                            style: TextStyle(
                              fontSize: 18,
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
