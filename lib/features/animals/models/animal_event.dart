class AnimalEvent {
  final String id;
  final String animalId; // <--- Agregamos esto para evitar confusiones
  final String type;
  final DateTime eventDate; // Nosotros usamos este nombre
  final double? numericValue; // Nosotros usamos este nombre
  final String? notes;

  AnimalEvent({
    required this.id,
    required this.animalId,
    required this.type,
    required this.eventDate,
    this.numericValue,
    this.notes,
  });

  // Mapper simple por si lo necesitas
  factory AnimalEvent.fromMap(Map<String, dynamic> map) {
    return AnimalEvent(
      id: map['id'],
      animalId: map['animalId'],
      type: map['type'],
      eventDate: DateTime.parse(map['date']),
      numericValue: map['value'],
      notes: map['notes'],
    );
  }
}
