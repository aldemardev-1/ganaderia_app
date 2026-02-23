import 'package:flutter/material.dart';
import 'package:drift/drift.dart' as drift;
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../services/database/app_database.dart';
import '../repositories/animal_repository.dart';

class QuickEventModal extends StatefulWidget {
  final Animal animal;
  final String eventType; // 'WEIGHING' o 'MILK'

  const QuickEventModal({
    super.key,
    required this.animal,
    required this.eventType,
  });

  @override
  State<QuickEventModal> createState() => _QuickEventModalState();
}

class _QuickEventModalState extends State<QuickEventModal> {
  final _valueController = TextEditingController();
  DateTime _selectedDate = DateTime.now();
  bool _isLoading = false;
  final AnimalRepository _repo = AnimalRepository();

  @override
  Widget build(BuildContext context) {
    final isWeighing = widget.eventType == 'WEIGHING';
    final unit = isWeighing ? 'Kg' : 'Litros';
    final title = isWeighing ? 'Registrar Pesaje' : 'Registrar Leche';
    final color = isWeighing ? Colors.green : Colors.blue;
    final icon =
        isWeighing ? FontAwesomeIcons.weightScale : FontAwesomeIcons.glassWater;

    return Padding(
      // Esto hace que el modal suba cuando sale el teclado
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
        left: 20,
        right: 20,
        top: 20,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              FaIcon(icon, color: color),
              const SizedBox(width: 10),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          // Fila: Fecha y Valor
          Row(
            children: [
              // Selector de Fecha
              Expanded(
                child: InkWell(
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: _selectedDate,
                      firstDate: DateTime(2020),
                      lastDate: DateTime.now(),
                    );
                    if (picked != null) setState(() => _selectedDate = picked);
                  },
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Fecha',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                    ),
                    child: Text(DateFormat('dd/MM/yyyy').format(_selectedDate)),
                  ),
                ),
              ),
              const SizedBox(width: 15),
              // Input de Valor
              Expanded(
                child: TextField(
                  controller: _valueController,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  autofocus: true, // Abre el teclado de una
                  decoration: InputDecoration(
                    labelText: 'Valor ($unit)',
                    border: const OutlineInputBorder(),
                    suffixText: unit,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),

          SizedBox(
            width: double.infinity,
            height: 50,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: color),
              onPressed: _isLoading ? null : _save,
              child:
                  _isLoading
                      ? const CircularProgressIndicator(color: Colors.white)
                      : const Text(
                        "GUARDAR",
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
            ),
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Future<void> _save() async {
    if (_valueController.text.isEmpty) return;

    setState(() => _isLoading = true);

    try {
      final value = double.parse(_valueController.text.replaceAll(',', '.'));

      final event = AnimalEventsCompanion(
        id: drift.Value(const Uuid().v4()),
        animalId: drift.Value(widget.animal.id),
        type: drift.Value(widget.eventType),
        value: drift.Value(value),
        date: drift.Value(_selectedDate),
        createdAt: drift.Value(DateTime.now()),
      );

      await _repo.saveEvent(event);

      if (mounted) {
        Navigator.pop(context, true); // Retorna true para actualizar lista
      }
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text("Error: $e")));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }
}
