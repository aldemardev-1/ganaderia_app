import 'package:flutter/material.dart';
import 'package:drift/drift.dart' as drift; // Importante para drift.Value
import 'package:uuid/uuid.dart'; // Importante para IDs únicos
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../services/database/app_database.dart';
import '../repositories/animal_repository.dart';
import '../../../shared/utils/debouncer.dart';
import './create_animal_screen.dart';
import './animal_detail_screen.dart';
import '../widgets/quick_event_modal.dart';

class AnimalsScreen extends StatefulWidget {
  final Farm farm;

  const AnimalsScreen({super.key, required this.farm});

  @override
  State<AnimalsScreen> createState() => _AnimalsScreenState();
}

class _AnimalsScreenState extends State<AnimalsScreen> {
  final AnimalRepository _repository = AnimalRepository();
  final _debouncer = Debouncer(milliseconds: 500);

  // Estado de la lista
  List<Animal> _animals = [];
  bool _isLoading = true;
  bool _isSearching = false;
  final TextEditingController _searchController = TextEditingController();

  // --- VARIABLES PARA MODO SELECCIÓN (SANIDAD MASIVA) ---
  bool _isSelectionMode = false;
  Set<String> _selectedAnimalIds = {};

  @override
  void initState() {
    super.initState();
    _fetchAnimals();
  }

  // --- CARGA DE DATOS (AHORA ES 100% LOCAL Y RÁPIDA) ---
  void _fetchAnimals({String? query}) async {
    setState(() => _isLoading = true);
    try {
      final results =
          query != null && query.isNotEmpty
              ? await _repository.searchAnimals(
                farmId: widget.farm.id.toString(),
                query: query,
              )
              // AQUÍ ESTÁ LA MAGIA: Siempre lee localmente para ser instantáneo
              : await _repository.getAnimalsLocal(widget.farm.id);

      setState(() {
        _animals = results;
        _isLoading = false;
      });
    } catch (e) {
      print("Error cargando animales: $e");
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        elevation: 0,
        // Si estamos seleccionando, el header se pone oscuro
        backgroundColor:
            _isSelectionMode
                ? Colors.grey[800]
                : (_isSearching ? Colors.white : Colors.green[700]),
        iconTheme: IconThemeData(
          color:
              _isSearching && !_isSelectionMode ? Colors.black : Colors.white,
        ),

        // TÍTULO DINÁMICO
        title:
            _isSelectionMode
                ? Text(
                  "${_selectedAnimalIds.length} seleccionados",
                  style: const TextStyle(color: Colors.white),
                )
                : (_isSearching
                    ? TextField(
                      controller: _searchController,
                      autofocus: true,
                      style: const TextStyle(color: Colors.black),
                      decoration: const InputDecoration(
                        hintText: 'Buscar arete...',
                        border: InputBorder.none,
                        hintStyle: TextStyle(color: Colors.grey),
                      ),
                      onChanged:
                          (val) =>
                              _debouncer.run(() => _fetchAnimals(query: val)),
                    )
                    : Text(
                      widget.farm.name,
                      style: const TextStyle(color: Colors.white),
                    )),

        actions: [
          // --- ACCIONES EN MODO SELECCIÓN ---
          if (_isSelectionMode) ...[
            IconButton(
              icon: const Icon(Icons.select_all),
              tooltip: "Seleccionar Todos",
              onPressed: () {
                setState(() {
                  // Si ya están todos, limpiar. Si no, seleccionar todos.
                  if (_selectedAnimalIds.length == _animals.length) {
                    _selectedAnimalIds.clear();
                  } else {
                    _selectedAnimalIds = _animals.map((a) => a.id).toSet();
                  }
                });
              },
            ),
            IconButton(
              icon: const Icon(Icons.check_circle, color: Colors.greenAccent),
              tooltip: "Aplicar Sanidad",
              onPressed: () {
                if (_selectedAnimalIds.isEmpty) return;
                _showMassHealthDialog(); // Abrir diálogo masivo
              },
            ),
          ],

          // --- ACCIONES NORMALES ---
          if (!_isSelectionMode) ...[
            IconButton(
              icon: Icon(_isSearching ? Icons.close : Icons.search),
              onPressed: () {
                setState(() {
                  _isSearching = !_isSearching;
                  if (!_isSearching) {
                    _searchController.clear();
                    _fetchAnimals();
                  }
                });
              },
            ),
            if (!_isSearching)
              IconButton(
                icon: const Icon(Icons.cloud_upload),
                onPressed: _syncData,
              ),
          ],
        ],
      ),
      body:
          _isLoading
              ? const Center(
                child: CircularProgressIndicator(color: Colors.green),
              )
              : _animals.isEmpty
              ? _buildEmptyState()
              : RefreshIndicator(
                onRefresh: () async => _fetchAnimals(),
                child: ListView.builder(
                  itemCount: _animals.length,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 8,
                  ),
                  itemBuilder:
                      (context, index) => _buildAnimalCard(_animals[index]),
                ),
              ),
      floatingActionButton:
          !_isSelectionMode
              ? FloatingActionButton.extended(
                heroTag: 'animals_fab',
                backgroundColor: Colors.green[800],
                onPressed: _navigateToCreate,
                icon: const Icon(Icons.add, color: Colors.white),
                label: const Text(
                  "NUEVO",
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              )
              : null,
    );
  }

  // --- TARJETA DE ANIMAL ---
  Widget _buildAnimalCard(Animal animal) {
    final isMale = animal.gender == 'MALE';
    final genderColor = isMale ? Colors.blue : Colors.pink;
    final genderBg = isMale ? Colors.blue[50] : Colors.pink[50];

    // Verificar si está seleccionada
    final isSelected = _selectedAnimalIds.contains(animal.id);

    return Card(
      elevation: 2,
      // Color verde suave si está seleccionada
      color: isSelected ? Colors.green[50] : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(15),
        side:
            isSelected
                ? const BorderSide(color: Colors.green, width: 2)
                : BorderSide.none,
      ),
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(color: genderBg, shape: BoxShape.circle),
          child: Center(
            child: FaIcon(
              isMale ? FontAwesomeIcons.mars : FontAwesomeIcons.venus,
              color: genderColor,
              size: 22,
            ),
          ),
        ),
        title: Text(
          animal.code,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${animal.breed ?? "Mestizo"}',
              style: TextStyle(color: Colors.grey[600]),
            ),
            const SizedBox(height: 4),
            // Badge de Estado
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color:
                    animal.status == 'ACTIVE'
                        ? Colors.green[100]
                        : Colors.orange[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                animal.status,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color:
                      animal.status == 'ACTIVE'
                          ? Colors.green[800]
                          : Colors.orange[800],
                ),
              ),
            ),
          ],
        ),

        // CHECKBOX O MENÚ DE ACCIONES
        trailing:
            _isSelectionMode
                ? Checkbox(
                  value: isSelected,
                  activeColor: Colors.green,
                  onChanged: (val) {
                    setState(() {
                      if (val == true)
                        _selectedAnimalIds.add(animal.id);
                      else
                        _selectedAnimalIds.remove(animal.id);
                    });
                  },
                )
                : Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          '${animal.currentWeight ?? 0}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Text(
                          'Kg',
                          style: TextStyle(fontSize: 12, color: Colors.grey),
                        ),
                      ],
                    ),
                    const SizedBox(width: 4),
                    // Menú de 3 puntos (Individual)
                    PopupMenuButton<String>(
                      onSelected: (value) => _handleQuickAction(value, animal),
                      itemBuilder:
                          (context) => [
                            const PopupMenuItem(
                              value: 'WEIGHING',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.monitor_weight,
                                    color: Colors.green,
                                  ),
                                  SizedBox(width: 8),
                                  Text('Pesar'),
                                ],
                              ),
                            ),
                            if (!isMale)
                              const PopupMenuItem(
                                value: 'MILK',
                                child: Row(
                                  children: [
                                    Icon(Icons.water_drop, color: Colors.blue),
                                    SizedBox(width: 8),
                                    Text('Leche'),
                                  ],
                                ),
                              ),
                          ],
                    ),
                  ],
                ),
        onTap: () {
          if (_isSelectionMode) {
            setState(() {
              if (isSelected)
                _selectedAnimalIds.remove(animal.id);
              else
                _selectedAnimalIds.add(animal.id);
              if (_selectedAnimalIds.isEmpty) _isSelectionMode = false;
            });
          } else {
            _navigateToDetail(animal);
          }
        },
        onLongPress: () {
          setState(() {
            _isSelectionMode = true;
            _selectedAnimalIds.add(animal.id);
          });
        },
      ),
    );
  }

  // --- LÓGICA DE SANIDAD MASIVA (EL DIÁLOGO) ---
  void _showMassHealthDialog() {
    final noteController = TextEditingController();
    DateTime selectedDate = DateTime.now();

    showDialog(
      context: context,
      builder:
          (ctx) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: Row(
                    children: [
                      const Icon(FontAwesomeIcons.syringe, color: Colors.red),
                      const SizedBox(width: 10),
                      Text("Sanidad (${_selectedAnimalIds.length})"),
                    ],
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text("Aplicar a todos los seleccionados:"),
                      const SizedBox(height: 15),
                      TextField(
                        controller: noteController,
                        decoration: const InputDecoration(
                          labelText: 'Producto / Nota',
                          hintText: 'Ej: Aftosa Lote 1, Vitamina...',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.edit_note),
                        ),
                      ),
                      const SizedBox(height: 15),
                      InkWell(
                        onTap: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: selectedDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now(),
                          );
                          if (picked != null)
                            setDialogState(() => selectedDate = picked);
                        },
                        child: InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Fecha de Aplicación',
                            border: OutlineInputBorder(),
                            prefixIcon: Icon(Icons.calendar_today),
                          ),
                          child: Text(
                            "${selectedDate.day}/${selectedDate.month}/${selectedDate.year}",
                            style: const TextStyle(fontSize: 16),
                          ),
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: const Text(
                        "CANCELAR",
                        style: TextStyle(color: Colors.grey),
                      ),
                    ),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                      ),
                      onPressed: () {
                        if (noteController.text.isEmpty) return;
                        Navigator.pop(ctx);
                        _applyMassEvent(noteController.text, selectedDate);
                      },
                      child: const Text(
                        "APLICAR",
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
          ),
    );
  }

  // --- EJECUTAR GUARDADO MASIVO LOCAL ---
  Future<void> _applyMassEvent(String note, DateTime date) async {
    setState(() => _isLoading = true);

    try {
      List<AnimalEventsCompanion> events = [];

      for (String id in _selectedAnimalIds) {
        events.add(
          AnimalEventsCompanion(
            id: drift.Value(const Uuid().v4()),
            animalId: drift.Value(id),
            type: const drift.Value('VACCINATION'),
            date: drift.Value(date),
            notes: drift.Value(note),
            createdAt: drift.Value(DateTime.now()),
          ),
        );
      }

      await _repository.saveBatchEvents(events);

      setState(() {
        _isLoading = false;
        _isSelectionMode = false;
        _selectedAnimalIds.clear();
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text("✅ Aplicado a ${events.length} animales"),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      print(e);
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text("Error: $e"), backgroundColor: Colors.red),
        );
      }
    }
  }

  // --- MANEJO DE ACCIÓN RÁPIDA INDIVIDUAL (POPUP) ---
  void _handleQuickAction(String action, Animal animal) async {
    final result = await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (_) => QuickEventModal(animal: animal, eventType: action),
    );

    // Al volver, refrescamos la lista LOCALMENTE. El usuario verá su peso nuevo de una vez.
    if (result == true) {
      _fetchAnimals();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text("✅ Registro guardado localmente")),
      );
    }
  }

  // --- SINCRONIZACIÓN DEFINITIVA Y SEGURA ---
  Future<void> _syncData() async {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('☁️ Sincronizando datos...'),
        duration: Duration(seconds: 2),
      ),
    );

    try {
      // 1. SUBIMOS animales creados recientemente (como el 005)
      await _repository.uploadLocalAnimals();

      // 2. SUBIMOS todos los eventos (pesajes/vacunas) a la base de datos Java
      final uploadedCount = await _repository.syncEventsWithServer();

      // Pausa técnica para que PostgreSQL procese los UPDATE
      if (uploadedCount > 0) {
        await Future.delayed(const Duration(seconds: 1));
      }

      // 3. DESCARGAMOS la lista oficial desde Java para dejar el celular limpio y actualizado
      await _repository.downloadAnimalsFromWeb(widget.farm.id);

      if (mounted) {
        // Refrescamos la pantalla (ahora leerá la base local que acabamos de descargar)
        _fetchAnimals();

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('✅ Sincronización Exitosa'),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Error Sync: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          FaIcon(FontAwesomeIcons.cow, size: 80, color: Colors.grey[300]),
          const SizedBox(height: 16),
          Text(
            _isSearching ? 'No encontrado' : 'Sin animales',
            style: const TextStyle(color: Colors.grey, fontSize: 16),
          ),
        ],
      ),
    );
  }

  void _navigateToCreate() async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => CreateAnimalScreen(farmId: widget.farm.id),
      ),
    );
    // Si se creó con éxito, recargamos la lista local instantáneamente.
    if (result == true) _fetchAnimals();
  }

  void _navigateToDetail(Animal animal) async {
    await Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => AnimalDetailScreen(animal: animal)),
    );
    _fetchAnimals();
  }
}
