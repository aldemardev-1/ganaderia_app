import '../../../services/api_client.dart';
import '../../../services/database/app_database.dart' hide AnimalEvent;
import 'package:drift/drift.dart';
import '../models/animal_event.dart';
import 'package:dio/dio.dart'; // Agregado para poder manejar errores de red específicos

class AnimalRepository {
  final ApiClient _apiClient = ApiClient();
  final AppDatabase _database = AppDatabase();

  // Obtener animales por finca (Estrategia Offline-First)
  // Obtener animales (Estrategia: SIEMPRE leer local, actualizar internet si se puede)
  Future<List<Animal>> getAnimals(String farmId) async {
    try {
      // 1. Descargar de Internet
      final response = await _apiClient.dio.get('/animals/by-farm/$farmId');
      final data = response.data['data'] as List;

      final List<Animal> animalsFromWeb =
          data.map((json) {
            return Animal(
              id: json['id'],
              code: json['code'],
              gender: json['gender'],
              status: json['status'],
              farmId: farmId,
              breed: json['breed'],
              currentWeight:
                  json['currentWeight'] != null
                      ? (json['currentWeight'] as num).toDouble()
                      : 0.0,
              birthDate:
                  json['birthDate'] != null
                      ? DateTime.parse(json['birthDate'])
                      : null,
            );
          }).toList();

      // 2. Si la descarga fue exitosa, LIMPIAMOS la basura local de esta finca
      await _database.clearAnimalsByFarm(farmId);

      // 3. Guardamos la lista fresca y limpia que llegó del servidor
      await _database.saveAnimals(animalsFromWeb);

      print('☁️ Sincronización limpia: ${animalsFromWeb.length} animales.');
    } catch (e) {
      print('⚠️ Error de red o modo Offline: Usando datos locales... ($e)');
      // Si falla internet, NO borramos nada y mostramos lo que tengamos guardado
    }

    // 4. Retornamos siempre de la base de datos local
    return await _database.getAnimalsByFarm(farmId);
  }

  // Guardar o Actualizar Animal (Sirve para Crear y Editar)
  Future<void> createAnimalOffline(Animal animal) async {
    // CAMBIO CLAVE: Usamos insertOnConflictUpdate en lugar de insert
    // Esto hace la magia: Si el ID no existe -> Crea. Si existe -> Actualiza.
    await _database.into(_database.animals).insertOnConflictUpdate(animal);
    print('💾 Animal guardado/actualizado localmente: ${animal.code}');

    // 2. Intentar subir a la nube (La lógica sigue igual)
    try {
      final dataToSend = {
        "id": animal.id,
        "code": animal.code,
        "breed": animal.breed,
        "gender": animal.gender,
        "status": animal.status,
        "currentWeight": animal.currentWeight,
        "birthDate":
            animal.birthDate?.toIso8601String().split('T')[0], // Limpiar fecha
        "farmId": animal.farmId,
      };

      // Nota: Tu backend Java ya usa .save(), así que este POST también sirve para actualizar
      await _apiClient.dio.post('/animals', data: dataToSend);
      print('☁️ ¡Cambios subidos al servidor Java!');
    } catch (e) {
      print('⚠️ Modo Offline: Cambios guardados localmente. Error nube: $e');
    }
  }

  // 1. LEER LOCALMENTE (Instantáneo, no borra los cambios recientes que aún no suben)
  Future<List<Animal>> getAnimalsLocal(String farmId) async {
    return await _database.getAnimalsByFarm(farmId);
  }

  // 2. DESCARGAR DE LA NUBE (Solo se usará al presionar el botón de Sincronizar)
  Future<void> downloadAnimalsFromWeb(String farmId) async {
    try {
      final response = await _apiClient.dio.get('/animals/by-farm/$farmId');
      final data = response.data['data'] as List;

      final List<Animal> animalsFromWeb =
          data.map((json) {
            return Animal(
              id: json['id'],
              code: json['code'],
              gender: json['gender'],
              status: json['status'],
              farmId: farmId,
              breed: json['breed'],
              currentWeight:
                  json['currentWeight'] != null
                      ? (json['currentWeight'] as num).toDouble()
                      : 0.0,
              birthDate:
                  json['birthDate'] != null
                      ? DateTime.parse(json['birthDate'])
                      : null,
            );
          }).toList();

      // Limpiamos y guardamos la verdad absoluta del servidor
      await _database.clearAnimalsByFarm(farmId);
      await _database.saveAnimals(animalsFromWeb);
    } catch (e) {
      print('⚠️ Error descargando de internet: $e');
    }
  }

  // Sincronización Manual: Empujar TODO lo local al servidor
  Future<int> syncAllAnimals(String farmId) async {
    final localAnimals = await _database.getAnimalsByFarm(farmId);
    int uploadedCount = 0;

    print('🔄 Iniciando sincronización de ${localAnimals.length} animales...');

    for (final animal in localAnimals) {
      try {
        final dataToSend = {
          "id": animal.id,
          "code": animal.code,
          "breed": animal.breed,
          "gender": animal.gender,
          "status": animal.status,
          "currentWeight": animal.currentWeight,
          "birthDate": animal.birthDate?.toIso8601String().split('T')[0],
          "farmId": animal.farmId,
        };

        await _apiClient.dio.post('/animals', data: dataToSend);
        uploadedCount++;
      } catch (e) {
        print('⚠️ Error subiendo ${animal.code}: $e');
      }
    }

    return uploadedCount;
  }

  // Borrar Animal (Intenta Server -> Luego Local)
  Future<void> deleteAnimal(String id) async {
    try {
      await _apiClient.dio.delete('/animals/$id');
      print('☁️ Vaca eliminada del servidor');
    } catch (e) {
      print('⚠️ No se pudo borrar de la nube (¿Sin internet?): $e');
    }

    await (_database.delete(_database.animals)
      ..where((a) => a.id.equals(id))).go();
    print('🗑️ Vaca eliminada del celular');
  }

  Future<List<Animal>> searchAnimals({
    required String farmId,
    String? query,
    String? gender,
    String? status,
  }) async {
    try {
      final Map<String, dynamic> params = {'farmId': farmId};

      if (query != null && query.isNotEmpty) params['query'] = query;
      if (gender != null) params['gender'] = gender;
      if (status != null) params['status'] = status;

      final response = await _apiClient.dio.get(
        '/animals/search',
        queryParameters: params,
      );

      if (response.statusCode == 200) {
        final List<dynamic> data = response.data;
        try {
          return data.map((json) {
            final Map<String, dynamic> jsonCompleto = Map<String, dynamic>.from(
              json,
            );
            jsonCompleto['farmId'] = farmId;
            return Animal.fromJson(jsonCompleto);
          }).toList();
        } catch (e) {
          print("🔴 ERROR GRAVE PARSEANDO EL JSON: $e");
          return [];
        }
      }
      return [];
    } catch (e) {
      print("Error searching animals: $e");
      return [];
    }
  }

  Future<void> deleteAnimalLocal(String id) async {
    await (_database.delete(_database.animals)
      ..where((t) => t.id.equals(id))).go();
  }

  Future<void> saveEvent(AnimalEventsCompanion event) async {
    await _database.into(_database.animalEvents).insert(event);

    if (event.type.value == 'WEIGHING' && event.value.value != null) {
      await (_database.update(_database.animals)
        ..where((a) => a.id.equals(event.animalId.value))).write(
        AnimalsCompanion(
          currentWeight: Value(event.value.value),
          updatedAt: Value(DateTime.now()),
        ),
      );
    }
  }

  Future<List<AnimalEvent>> getEvents(String animalId) async {
    final query =
        _database.select(_database.animalEvents)
          ..where((e) => e.animalId.equals(animalId))
          ..orderBy([
            (e) => OrderingTerm(expression: e.date, mode: OrderingMode.desc),
          ]);

    final result = await query.get();

    return result.map((row) {
      return AnimalEvent(
        id: row.id,
        animalId: row.animalId,
        type: row.type,
        eventDate: row.date,
        numericValue: row.value,
        notes: row.notes,
      );
    }).toList();
  }

  Future<void> saveBatchEvents(List<AnimalEventsCompanion> events) async {
    await _database.batch((batch) {
      batch.insertAll(_database.animalEvents, events);
    });
  }

  Future<int> syncEventsWithServer() async {
    // ORDENAR POR FECHA ASCENDENTE
    final query = _database.select(_database.animalEvents)..orderBy([
      (t) => OrderingTerm(expression: t.date, mode: OrderingMode.asc),
    ]);

    final localEvents = await query.get();

    if (localEvents.isEmpty) return 0;

    print("☁️ Subiendo ${localEvents.length} eventos ordenados...");

    final List<Map<String, dynamic>> payload =
        localEvents
            .map(
              (e) => {
                "id":
                    e.id, // 🚀 AÑADIDO: Mandamos el ID para que Java haga UPSERT y no duplique
                "animalId": e.animalId,
                "type": e.type,
                "eventDate": e.date.toIso8601String(),
                "numericValue": e.value,
                "notes": e.notes ?? "",
              },
            )
            .toList();

    try {
      final response = await _apiClient.dio.post(
        '/events/batch',
        data: payload,
      );

      if (response.statusCode == 201 || response.statusCode == 200) {
        // 🚀 EL TRUCO DE RETENCIÓN DE DATOS (15 DÍAS)
        // En lugar de borrar toda la tabla de un golpe, calculamos la fecha de hace 15 días.
        final limitDate = DateTime.now().subtract(const Duration(days: 15));

        // Y le decimos a la base de datos: Borra SOLO los eventos más viejos que esa fecha.
        // Así el celular mantiene siempre un "espejo" reciente para el Dashboard.
        await (_database.delete(_database.animalEvents)
          ..where((t) => t.date.isSmallerThanValue(limitDate))).go();

        return localEvents.length;
      } else {
        throw Exception("Error del servidor: ${response.statusCode}");
      }
    } catch (e) {
      print("❌ Error subiendo eventos: $e");
      rethrow;
    }
  }

  // --- EL FRENO DE EMERGENCIA ESTÁ AQUÍ ---
  Future<void> uploadLocalAnimals() async {
    final animals = await _database.select(_database.animals).get();

    for (var a in animals) {
      try {
        await _apiClient.dio.post(
          '/animals',
          data: {
            "id": a.id,
            "code": a.code,
            "breed": a.breed ?? "Mestizo",
            "gender": a.gender,
            // Aseguramos formato YYYY-MM-DD
            "birthDate": a.birthDate?.toIso8601String().split("T")[0],
            "farmId": a.farmId,
            "status": a.status,
            "currentWeight": a.currentWeight ?? 0.0,
          },
        );
        print("✅ Vaca ${a.code} asegurada en la nube.");
      } on DioException catch (e) {
        // Ignoramos si el servidor dice "200" o si ya existe (a veces el POST sobre uno existente no falla en Spring)
        print(
          "⚠️ Posible conflicto o error al subir vaca ${a.code}: ${e.response?.statusCode}",
        );

      
        if (e.response?.statusCode == 400) {
          throw Exception(
            "El servidor rechazó los datos de la vaca ${a.code}. Revisa los campos obligatorios.",
          );
        }
      } catch (e) {
        print("❌ Error general subiendo vaca ${a.code}: $e");
        throw Exception("Fallo de conexión al asegurar animales.");
      }
    }
  }
}
