import 'dart:io';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;

// 1. IMPORTA LAS TABLAS (No los modelos)
import 'tables/farms_table.dart';
import 'tables/animals_table.dart';
import 'tables/animalevents_table.dart'; // <--- Asegúrate de que el archivo se llame así

// Importante: Este nombre de archivo se generará automáticamente
part 'app_database.g.dart';

// 2. USA EL NOMBRE DE LA CLASE DE LA TABLA (AnimalEvents)
@DriftDatabase(tables: [Farms, Animals, AnimalEvents])
class AppDatabase extends _$AppDatabase {
  // PATRÓN SINGLETON:
  static final AppDatabase _instance = AppDatabase._internal();

  factory AppDatabase() => _instance;

  AppDatabase._internal() : super(_openConnection());

  @override
  int get schemaVersion => 1;
  // NOTA: Si ya tenías la app instalada, es posible que debas subir la versión a 2
  // o desinstalar la app del emulador para que cree la tabla nueva.

  // --- MÉTODOS PARA GUARDAR Y LEER (Queries) ---

  // 1. Guardar una lista de fincas
  Future<void> saveFarms(List<Farm> farmsList) async {
    await batch((batch) {
      batch.insertAllOnConflictUpdate(farms, farmsList);
    });
  }

  // 2. Leer todas las fincas
  Future<List<Farm>> getAllFarms() => select(farms).get();

  // 3. Borrar todo
  Future<void> clearAll() async {
    await delete(farms).go();
  }

  Future<void> clearAnimalsByFarm(String farmId) {
    return (delete(animals)..where((a) => a.farmId.equals(farmId))).go();
  }

  // 4. Guardar lista de animales
  Future<void> saveAnimals(List<Animal> animalsList) async {
    await batch((batch) {
      batch.insertAllOnConflictUpdate(animals, animalsList);
    });
  }

  // 5. Obtener animales de una finca
  Future<List<Animal>> getAnimalsByFarm(String farmId) {
    return (select(animals)..where((a) => a.farmId.equals(farmId))).get();
  }
}

LazyDatabase _openConnection() {
  return LazyDatabase(() async {
    final dbFolder = await getApplicationDocumentsDirectory();
    final file = File(p.join(dbFolder.path, 'ganaderia_offline.sqlite'));
    return NativeDatabase.createInBackground(file);
  });
}
