import 'package:dio/dio.dart';
import '../../../services/api_client.dart';
import '../../../services/storage_service.dart';

class AuthService {
  final ApiClient _apiClient = ApiClient();
  final StorageService _storage = StorageService();

  Future<bool> login(String email, String password) async {
    try {
      final response = await _apiClient.dio.post(
        '/auth/authenticate',
        data: {'email': email, 'password': password},
      );

      if (response.statusCode == 200) {
        // ¡Éxito! Guardamos el token
        final token = response.data['token'];
        await _storage.saveToken(token);
        return true;
      }
      return false;
    } on DioException catch (e) {
      // Manejo básico de errores (Credenciales malas, servidor caído)
      print('Error Login: ${e.response?.data ?? e.message}');
      throw Exception(e.response?.data['message'] ?? 'Error al iniciar sesión');
    }
  }

  Future<void> logout() async {
    await _storage.deleteToken();
  }
}
