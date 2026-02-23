import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class StorageService {
  // Instancia única (Singleton)
  final _storage = const FlutterSecureStorage();

  // Claves
  static const _tokenKey = 'JWT_TOKEN';

  // Guardar Token
  Future<void> saveToken(String token) async {
    await _storage.write(key: _tokenKey, value: token);
  }

  // Leer Token (Para ver si ya estamos logueados)
  Future<String?> getToken() async {
    return await _storage.read(key: _tokenKey);
  }

  // Borrar Token (Cerrar Sesión)
  Future<void> deleteToken() async {
    await _storage.delete(key: _tokenKey);
  }
}
