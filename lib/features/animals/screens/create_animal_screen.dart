import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:uuid/uuid.dart';
import '../../../services/database/app_database.dart';
import '../repositories/animal_repository.dart';
// IMPORTAMOS LA PANTALLA DEL ESCÁNER PARA USARLA DESDE AQUÍ
import 'scanner_screen.dart';

class CreateAnimalScreen extends StatefulWidget {
  final String farmId;
  final Animal? animalToEdit;
  final String?
  initialCode; // 🚀 Recibimos el código escaneado desde el Dashboard

  const CreateAnimalScreen({
    super.key,
    required this.farmId,
    this.animalToEdit,
    this.initialCode, // 🚀
  });

  @override
  State<CreateAnimalScreen> createState() => _CreateAnimalScreenState();
}

class _CreateAnimalScreenState extends State<CreateAnimalScreen> {
  final _formKey = GlobalKey<FormState>();
  final _codeCtrl = TextEditingController();
  final _breedCtrl = TextEditingController();
  final _weightCtrl = TextEditingController();

  String _gender = 'FEMALE';
  String _status = 'ACTIVE';
  bool _isLoading = false;

  final AnimalRepository _repository = AnimalRepository();

  @override
  void initState() {
    super.initState();

    // 🪄 MAGIA 1: Si venimos del escáner del Dashboard, autocompletamos
    if (widget.initialCode != null) {
      _codeCtrl.text = widget.initialCode!;
    }

    if (widget.animalToEdit != null) {
      final a = widget.animalToEdit!;
      _codeCtrl.text = a.code;
      _breedCtrl.text = a.breed ?? '';
      _weightCtrl.text = a.currentWeight?.toString() ?? '';
      _gender = a.gender;
      _status = a.status;
    }
  }

  Future<void> _saveAnimal() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);

    try {
      final isEditing = widget.animalToEdit != null;

      final animalToSave = Animal(
        id: isEditing ? widget.animalToEdit!.id : const Uuid().v4(),
        code: _codeCtrl.text.trim(),
        breed: _breedCtrl.text.trim(),
        gender: _gender,
        status: _status,
        farmId: widget.farmId,
        currentWeight:
            double.tryParse(_weightCtrl.text.replaceAll(',', '.')) ?? 0.0,
        birthDate: isEditing ? widget.animalToEdit!.birthDate : DateTime.now(),
        photoUrl: isEditing ? widget.animalToEdit!.photoUrl : null,
        createdAt: isEditing ? widget.animalToEdit!.createdAt : DateTime.now(),
        updatedAt: DateTime.now(),
      );

      await _repository.createAnimalOffline(animalToSave);

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              isEditing
                  ? '✅ Animal actualizado correctamente'
                  : '🐮 Animal guardado en el celular',
            ),
            backgroundColor: Colors.green,
          ),
        );
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _deleteAnimal() async {
    final confirm = await showDialog<bool>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('¿Estás seguro?'),
            content: Text(
              'Vas a eliminar a "${widget.animalToEdit!.code}". Esta acción no se puede deshacer.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancelar'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(
                  'ELIMINAR',
                  style: TextStyle(
                    color: Colors.red,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
    );

    if (confirm != true) return;

    setState(() => _isLoading = true);

    try {
      await _repository.deleteAnimalLocal(widget.animalToEdit!.id);

      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('🗑️ Animal eliminado')));
        Navigator.pop(context, true);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Error al eliminar: $e')));
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.animalToEdit != null;

    return Scaffold(
      appBar: AppBar(title: Text(isEditing ? 'Editar Animal' : 'Nuevo Animal')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              const FaIcon(FontAwesomeIcons.cow, size: 60, color: Colors.green),
              const SizedBox(height: 20),

              // 🚀 CAMPO DE CÓDIGO CON MAGIA 2 (BOTÓN DE CÁMARA INCORPORADO)
              TextFormField(
                controller: _codeCtrl,
                decoration: InputDecoration(
                  labelText: 'Código / Arete Visual',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.tag),
                  // Botón flotante dentro de la caja de texto
                  suffixIcon: IconButton(
                    icon: const Icon(
                      Icons.qr_code_scanner,
                      color: Colors.green,
                      size: 28,
                    ),
                    tooltip: 'Escanear arete',
                    onPressed: () async {
                      // Abre la cámara desde aquí
                      final scannedCode = await Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => const ScannerScreen(),
                        ),
                      );
                      // Si el usuario escaneó algo, se llena solo
                      if (scannedCode != null) {
                        setState(() {
                          _codeCtrl.text = scannedCode;
                        });
                      }
                    },
                  ),
                ),
                validator: (v) => v!.isEmpty ? 'Requerido' : null,
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _breedCtrl,
                decoration: const InputDecoration(
                  labelText: 'Raza (Ej: Brahman)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.category),
                ),
              ),
              const SizedBox(height: 16),

              TextFormField(
                controller: _weightCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Peso Actual (Kg)',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.monitor_weight),
                ),
              ),
              const SizedBox(height: 16),

              DropdownButtonFormField<String>(
                value: _gender,
                decoration: const InputDecoration(
                  labelText: 'Sexo',
                  border: OutlineInputBorder(),
                  prefixIcon: Icon(Icons.transgender),
                ),
                items: const [
                  DropdownMenuItem(value: 'FEMALE', child: Text('Hembra ♀')),
                  DropdownMenuItem(value: 'MALE', child: Text('Macho ♂')),
                ],
                onChanged: (v) => setState(() => _gender = v!),
              ),
              const SizedBox(height: 24),

              SizedBox(
                width: double.infinity,
                height: 50,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                  ),
                  onPressed: _isLoading ? null : _saveAnimal,
                  child:
                      _isLoading
                          ? const CircularProgressIndicator(color: Colors.white)
                          : Text(
                            isEditing ? 'ACTUALIZAR DATOS' : 'GUARDAR VACA',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                            ),
                          ),
                ),
              ),

              const SizedBox(height: 20),
              if (isEditing)
                SizedBox(
                  width: double.infinity,
                  height: 50,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.red, width: 2),
                      foregroundColor: Colors.red,
                    ),
                    icon: const Icon(Icons.delete_forever),
                    label: const Text(
                      'ELIMINAR ANIMAL',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed: _isLoading ? null : _deleteAnimal,
                  ),
                ),
              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
