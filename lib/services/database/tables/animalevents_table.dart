import 'package:drift/drift.dart';
import 'animals_table.dart'; // Importa la tabla de animales para la llave foránea

// El nombre de esta clase (AnimalEvents) es el que pones en @DriftDatabase
class AnimalEvents extends Table {
  TextColumn get id => text()();
  TextColumn get animalId => text().references(Animals, #id)();
  TextColumn get type => text()(); // 'WEIGHING', 'MILK', 'VACCINATION'
  RealColumn get value => real().nullable()();
  DateTimeColumn get date => dateTime()();
  TextColumn get notes => text().nullable()();
  DateTimeColumn get createdAt => dateTime().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
