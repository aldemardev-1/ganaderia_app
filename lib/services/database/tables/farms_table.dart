import 'package:drift/drift.dart';

// Así se verá la tabla "farms" en el celular
class Farms extends Table {
  // El ID será un String porque usamos UUIDs en el backend
  TextColumn get id => text()();
  TextColumn get name => text()();
  TextColumn get location => text()();
  TextColumn get userOwnerId => text()(); // Para saber de quién es

  @override
  Set<Column> get primaryKey => {id}; // La llave primaria es el ID
}
