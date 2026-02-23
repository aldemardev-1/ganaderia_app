import 'package:dio/dio.dart';
import '../../../services/api_client.dart';
import '../../../services/database/app_database.dart';

class FarmRepository {
  final ApiClient _apiClient = ApiClient();
  final AppDatabase _database = AppDatabase();

  // Esta función es la que usará la pantalla
  Future<List<Farm>> getFarms() async {
    try {
      // 1. INTENTAR: Descargar de Internet (Backend Java)
      // Nota: Asegúrate de que tu endpoint en Java sea GET /farms
      final response = await _apiClient.dio.get('/farms');

      final data =
          response.data['data']
              as List; // Asumiendo que tu backend devuelve { data: [...] }

      // 2. CONVERTIR: De JSON (Internet) a Objeto Local (Drift)
      final List<Farm> farmsToSave =
          data.map((json) {
            return Farm(
              id: json['id'],
              name: json['name'],
              location: json['location'],
              userOwnerId:
                  json['userOwnerId'] ??
                  'unknown', // Manejo de nulos por seguridad
            );
          }).toList();

      // 3. GUARDAR: Actualizar la base de datos local
      await _database.saveFarms(farmsToSave);

      print('✅ Fincas sincronizadas desde Internet: ${farmsToSave.length}');
      return farmsToSave;
    } on DioException catch (e) {
      // 4. FALLO: Si no hay internet o el servidor está caído...
      print('⚠️ Sin conexión ($e). Cargando datos locales...');

      // ... Cargamos lo que haya guardado en el celular
      final localFarms = await _database.getAllFarms();
      return localFarms;
    }
  }
}
