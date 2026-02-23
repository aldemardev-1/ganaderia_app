import 'package:drift/drift.dart';
import 'farms_table.dart';

// En lib/services/database/app_database.dart

class Animals extends Table {
  TextColumn get id => text()();
  TextColumn get code => text()();
  TextColumn get breed => text().nullable()();
  TextColumn get gender => text()();
  TextColumn get status => text()();
  RealColumn get currentWeight => real().nullable()();
  DateTimeColumn get birthDate => dateTime().nullable()();

  // --- NUEVAS COLUMNAS (Para corregir el error) ---
  TextColumn get photoUrl => text().nullable()(); // Para la foto
  DateTimeColumn get createdAt =>
      dateTime().nullable()(); // Para saber cuándo se creó
  DateTimeColumn get updatedAt =>
      dateTime().nullable()(); // Para sincronización
  // ------------------------------------------------

  TextColumn get farmId => text().references(Farms, #id)();

  @override
  Set<Column> get primaryKey => {id};
}
