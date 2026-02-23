import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:timelines_plus/timelines_plus.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:uuid/uuid.dart'; // 🚀 IMPORTANTE PARA GENERAR EL ID DEL EVENTO
import '../../../services/database/app_database.dart' hide AnimalEvent;
import '../models/animal_event.dart';
import '../repositories/animal_repository.dart';
import '../../../services/api_client.dart';
import 'package:drift/drift.dart' as drift; // 🚀 AGREGA ESTO

class AnimalDetailScreen extends StatefulWidget {
  final Animal animal;

  const AnimalDetailScreen({super.key, required this.animal});

  @override
  State<AnimalDetailScreen> createState() => _AnimalDetailScreenState();
}

class _AnimalDetailScreenState extends State<AnimalDetailScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final AnimalRepository _repository = AnimalRepository();
  final ApiClient _apiClient = ApiClient();

  late Future<List<AnimalEvent>> _eventsFuture;

  String _currentGraphType = 'WEIGHING';
  bool _isSavingEvent = false;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  void _loadData() {
    setState(() {
      _eventsFuture = _getCombinedEvents();
    });
  }

  Future<List<AnimalEvent>> _getCombinedEvents() async {
    final localEvents = await _repository.getEvents(widget.animal.id);

    List<AnimalEvent> cloudEvents = [];
    try {
      final response = await _apiClient.dio.get(
        '/events/by-animal/${widget.animal.id}',
      );

      var data = response.data;
      List dynamicList = [];

      if (data is Map) {
        if (data.containsKey('data')) {
          var innerData = data['data'];
          if (innerData is Map && innerData.containsKey('content')) {
            dynamicList = innerData['content'];
          } else if (innerData is List) {
            dynamicList = innerData;
          }
        } else if (data.containsKey('content')) {
          dynamicList = data['content'];
        }
      } else if (data is List) {
        dynamicList = data;
      }

      cloudEvents =
          dynamicList.map((json) {
            return AnimalEvent(
              id: json['id'],
              animalId: json['animalId'],
              type: json['type'],
              eventDate: DateTime.parse(json['eventDate']),
              numericValue:
                  json['numericValue'] != null
                      ? (json['numericValue'] as num).toDouble()
                      : null,
              notes: json['notes'],
            );
          }).toList();
    } catch (e) {
      print("⚠️ Error obteniendo historial de la nube: $e");
    }

    final allEvents = [...localEvents, ...cloudEvents];
    final uniqueEvents = <String, AnimalEvent>{};
    for (var e in allEvents) {
      uniqueEvents[e.id] = e;
    }

    final finalLista = uniqueEvents.values.toList();
    finalLista.sort((a, b) => b.eventDate.compareTo(a.eventDate));

    return finalLista;
  }

  // 🚀 EL MODAL EMERGENTE PARA REGISTRAR DATOS RÁPIDAMENTE
  void _showAddEventModal(BuildContext context, String type) {
    final isMilk = type == 'MILK';
    final TextEditingController valueCtrl = TextEditingController();
    final TextEditingController notesCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true, // Para que suba con el teclado
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(25)),
      ),
      builder: (ctx) {
        return Padding(
          padding: EdgeInsets.only(
            bottom:
                MediaQuery.of(
                  ctx,
                ).viewInsets.bottom, // Sube si el teclado aparece
            left: 20,
            right: 20,
            top: 20,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Barrita superior de diseño
              Container(
                width: 50,
                height: 5,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              const SizedBox(height: 20),

              Row(
                children: [
                  Icon(
                    isMilk ? Icons.water_drop : Icons.monitor_weight,
                    color: isMilk ? Colors.blue : Colors.pink,
                    size: 30,
                  ),
                  const SizedBox(width: 15),
                  Text(
                    isMilk ? "Anotar Leche" : "Anotar Peso",
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              // Campo de Número (Teclado numérico grande)
              TextFormField(
                controller: valueCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                autofocus: true, // Abre el teclado automáticamente
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
                decoration: InputDecoration(
                  labelText:
                      isMilk ? "Litros producidos" : "Kilogramos actuales",
                  suffixText: isMilk ? "L" : "Kg",
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                  filled: true,
                  fillColor: Colors.grey[100],
                ),
              ),
              const SizedBox(height: 15),

              // Notas opcionales
              TextFormField(
                controller: notesCtrl,
                decoration: InputDecoration(
                  labelText: "Notas (Opcional)",
                  prefixIcon: const Icon(Icons.note_alt_outlined),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(15),
                  ),
                ),
              ),
              const SizedBox(height: 20),

              // Botón Guardar
              SizedBox(
                width: double.infinity,
                height: 55,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isMilk ? Colors.blue : Colors.pink,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  icon: const Icon(Icons.save, color: Colors.white),
                  label: const Text(
                    "GUARDAR REGISTRO",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  onPressed: () async {
                    if (valueCtrl.text.isEmpty) return;

                    final double numValue =
                        double.tryParse(valueCtrl.text.replaceAll(',', '.')) ??
                        0.0;

                    // 1. CREAMOS EL OBJETO CON EL FORMATO EXACTO DE DRIFT (Companion)
                    final newEvent = AnimalEventsCompanion(
                      id: drift.Value(const Uuid().v4()),
                      animalId: drift.Value(widget.animal.id),
                      type: drift.Value(type),
                      date: drift.Value(DateTime.now()), // Drift usa "date"
                      value: drift.Value(numValue), // Drift usa "value"
                      notes: drift.Value(
                        notesCtrl.text.trim().isNotEmpty
                            ? notesCtrl.text.trim()
                            : null,
                      ),
                    );

                    // 2. CAPTURAMOS EL MENSAJERO (Para quitar esa raya azul que tenías)
                    final messenger = ScaffoldMessenger.of(context);

                    // 3. Cerramos el panel emergente
                    Navigator.pop(ctx);
                    setState(() => _isSavingEvent = true);

                    try {
                      // 4. USAMOS LA FUNCIÓN REAL DE TU REPOSITORIO
                      await _repository.saveEvent(newEvent);

                      if (mounted) {
                        messenger.showSnackBar(
                          const SnackBar(
                            content: Text('✅ Registro guardado'),
                            backgroundColor: Colors.green,
                          ),
                        );
                        // ¡Recargamos la pantalla para ver el cambio inmediato!
                        _loadData();
                      }
                    } catch (e) {
                      if (mounted) {
                        messenger.showSnackBar(
                          SnackBar(
                            content: Text('Error: $e'),
                            backgroundColor: Colors.red,
                          ),
                        );
                      }
                    } finally {
                      setState(() => _isSavingEvent = false);
                    }
                  },
                ),
              ),
              const SizedBox(height: 30),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMale = widget.animal.gender == 'MALE';
    final mainColor = isMale ? Colors.blue[800]! : Colors.pink[600]!;
    final secondaryColor = isMale ? Colors.blue[50]! : Colors.pink[50]!;

    return Scaffold(
      backgroundColor: Colors.grey[50],

      // 🚀 ZONA DE BOTONES RÁPIDOS INFERIORES
      bottomNavigationBar: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Row(
            children: [
              // Botón Peso
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.pink[100],
                    foregroundColor: Colors.pink[800],
                    elevation: 0,
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(15),
                    ),
                  ),
                  icon: const Icon(Icons.monitor_weight),
                  label: const Text(
                    "Anotar Peso",
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  onPressed:
                      _isSavingEvent
                          ? null
                          : () => _showAddEventModal(context, 'WEIGHING'),
                ),
              ),

              // Botón Leche (SOLO PARA HEMBRAS)
              if (!isMale) ...[
                const SizedBox(width: 15),
                Expanded(
                  child: ElevatedButton.icon(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[100],
                      foregroundColor: Colors.blue[800],
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(15),
                      ),
                    ),
                    icon: const Icon(Icons.water_drop),
                    label: const Text(
                      "Anotar Leche",
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    onPressed:
                        _isSavingEvent
                            ? null
                            : () => _showAddEventModal(context, 'MILK'),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),

      body: Stack(
        children: [
          NestedScrollView(
            headerSliverBuilder: (context, innerBoxIsScrolled) {
              return [
                SliverAppBar(
                  expandedHeight: 260.0,
                  floating: false,
                  pinned: true,
                  backgroundColor: mainColor,
                  leading: IconButton(
                    icon: const Icon(Icons.arrow_back, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                  flexibleSpace: FlexibleSpaceBar(
                    centerTitle: true,
                    titlePadding: const EdgeInsets.only(bottom: 60),
                    title: Text(
                      widget.animal.code,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        shadows: [Shadow(color: Colors.black45, blurRadius: 2)],
                      ),
                    ),
                    background: Stack(
                      fit: StackFit.expand,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [mainColor.withOpacity(0.6), mainColor],
                            ),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.only(bottom: 80.0),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              FaIcon(
                                isMale
                                    ? FontAwesomeIcons.mars
                                    : FontAwesomeIcons.venus,
                                size: 60,
                                color: Colors.white.withOpacity(0.9),
                              ),
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.white.withOpacity(0.2),
                                  borderRadius: BorderRadius.circular(20),
                                ),
                                child: Text(
                                  widget.animal.breed ?? "Sin Raza",
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  bottom: TabBar(
                    controller: _tabController,
                    indicatorColor: Colors.white,
                    indicatorWeight: 4,
                    labelColor: Colors.white,
                    unselectedLabelColor: Colors.white60,
                    labelStyle: const TextStyle(fontWeight: FontWeight.bold),
                    tabs: const [
                      Tab(icon: Icon(Icons.info_outline), text: "INFO"),
                      Tab(icon: Icon(Icons.history), text: "HISTORIA"),
                      Tab(icon: Icon(Icons.show_chart), text: "EVOLUCIÓN"),
                    ],
                  ),
                ),
              ];
            },
            body: FutureBuilder<List<AnimalEvent>>(
              future: _eventsFuture,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                final events = snapshot.data ?? [];

                return TabBarView(
                  controller: _tabController,
                  children: [
                    _buildInfoTab(secondaryColor, mainColor),
                    _buildHistoryTab(mainColor, events),
                    _buildGraphTab(mainColor, events),
                  ],
                );
              },
            ),
          ),

          // Pantalla de carga superpuesta si estamos guardando algo
          if (_isSavingEvent)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(color: Colors.white),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInfoTab(Color bgColor, Color accentColor) {
    final a = widget.animal;
    final isMale = a.gender == 'MALE';

    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        _infoCard("Datos Biométricos", [
          _infoRow(Icons.tag, "Código Visual", a.code),
          _infoRow(Icons.category, "Raza", a.breed ?? "No registrada"),
          _infoRowWithColor(
            isMale ? FontAwesomeIcons.mars : FontAwesomeIcons.venus,
            "Sexo",
            isMale ? "Macho" : "Hembra",
            accentColor,
          ),
          _infoRow(
            Icons.cake,
            "Nacimiento",
            a.birthDate != null
                ? DateFormat('dd/MM/yyyy').format(a.birthDate!)
                : "No registrado",
          ),
        ], accentColor),
        const SizedBox(height: 20),
        _infoCard("Estado Productivo", [
          _infoRow(
            Icons.monitor_weight,
            "Peso Actual",
            "${a.currentWeight ?? 0} Kg",
          ),
          _infoRow(Icons.health_and_safety, "Estado", a.status),
          _infoRow(Icons.location_on, "Ubicación", "Potrero General"),
        ], accentColor),
      ],
    );
  }

  Widget _buildHistoryTab(Color color, List<AnimalEvent> events) {
    if (events.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.history, size: 60, color: Colors.grey[300]),
            const SizedBox(height: 10),
            const Text(
              "No hay eventos registrados",
              style: TextStyle(color: Colors.grey),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.only(
        left: 20.0,
        right: 20.0,
        top: 20.0,
        bottom: 100.0,
      ), // Padding extra abajo para que los botones no tapen la línea
      child: FixedTimeline.tileBuilder(
        theme: TimelineThemeData(
          nodePosition: 0,
          color: color,
          indicatorTheme: const IndicatorThemeData(position: 0, size: 20.0),
          connectorTheme: const ConnectorThemeData(thickness: 2.5),
        ),
        builder: TimelineTileBuilder.connected(
          connectionDirection: ConnectionDirection.before,
          itemCount: events.length,
          contentsBuilder: (context, index) {
            final event = events[index];
            return Padding(
              padding: const EdgeInsets.only(left: 12.0, bottom: 24.0),
              child: Card(
                elevation: 2,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _translateType(event.type),
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: event.type == 'MILK' ? Colors.blue : color,
                            ),
                          ),
                          Text(
                            DateFormat('dd/MM/yyyy').format(event.eventDate),
                            style: TextStyle(
                              color: Colors.grey[500],
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      if (event.notes != null && event.notes!.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          event.notes!,
                          style: const TextStyle(fontSize: 14),
                        ),
                      ],
                      if (event.numericValue != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (event.type == 'MILK' ? Colors.blue : color)
                                .withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: Text(
                            "${event.numericValue} ${event.type == 'MILK' ? 'L' : 'Kg'}",
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: event.type == 'MILK' ? Colors.blue : color,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            );
          },
          indicatorBuilder: (_, index) {
            final type = events[index].type;
            return DotIndicator(
              color:
                  type == 'WEIGHING'
                      ? color
                      : (type == 'MILK' ? Colors.blue : Colors.orange),
              child: Icon(
                type == 'WEIGHING'
                    ? Icons.monitor_weight
                    : (type == 'MILK'
                        ? Icons.water_drop
                        : Icons.local_hospital),
                size: 12,
                color: Colors.white,
              ),
            );
          },
          connectorBuilder:
              (_, index, ___) => SolidLineConnector(color: Colors.grey[300]),
        ),
      ),
    );
  }

  Widget _buildGraphTab(Color baseColor, List<AnimalEvent> events) {
    return StatefulBuilder(
      builder: (context, setGraphState) {
        final isWeight = _currentGraphType == 'WEIGHING';
        final activeColor = isWeight ? baseColor : Colors.blue;
        final unit = isWeight ? 'k' : 'L';
        final emptyMsg = isWeight ? 'pesajes' : 'registros de leche';

        final targetEvents =
            events.where((e) => e.type == _currentGraphType).toList();
        targetEvents.sort((a, b) => a.eventDate.compareTo(b.eventDate));

        return Padding(
          padding: const EdgeInsets.fromLTRB(
            20,
            20,
            20,
            100,
          ), // Padding extra abajo
          child: Column(
            children: [
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(12),
                ),
                padding: const EdgeInsets.all(4),
                child: Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap:
                            () => setGraphState(
                              () => _currentGraphType = 'WEIGHING',
                            ),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          decoration: BoxDecoration(
                            color: isWeight ? Colors.white : Colors.transparent,
                            borderRadius: BorderRadius.circular(8),
                            boxShadow:
                                isWeight
                                    ? [
                                      const BoxShadow(
                                        color: Colors.black12,
                                        blurRadius: 4,
                                      ),
                                    ]
                                    : [],
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.monitor_weight,
                                size: 16,
                                color: isWeight ? baseColor : Colors.grey,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                "Peso",
                                style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  color: isWeight ? baseColor : Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (widget.animal.gender == 'FEMALE')
                      Expanded(
                        child: GestureDetector(
                          onTap:
                              () => setGraphState(
                                () => _currentGraphType = 'MILK',
                              ),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 10),
                            decoration: BoxDecoration(
                              color:
                                  !isWeight ? Colors.white : Colors.transparent,
                              borderRadius: BorderRadius.circular(8),
                              boxShadow:
                                  !isWeight
                                      ? [
                                        const BoxShadow(
                                          color: Colors.black12,
                                          blurRadius: 4,
                                        ),
                                      ]
                                      : [],
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.water_drop,
                                  size: 16,
                                  color: !isWeight ? Colors.blue : Colors.grey,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  "Leche",
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color:
                                        !isWeight ? Colors.blue : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 30),
              Expanded(
                child:
                    targetEvents.length < 2
                        ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                isWeight ? Icons.show_chart : Icons.water_drop,
                                size: 60,
                                color: Colors.grey[300],
                              ),
                              const SizedBox(height: 10),
                              Text(
                                "Se necesitan al menos 2 $emptyMsg\npara ver la curva",
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.grey),
                              ),
                            ],
                          ),
                        )
                        : LineChart(
                          LineChartData(
                            gridData: FlGridData(
                              show: true,
                              drawVerticalLine: false,
                            ),
                            titlesData: FlTitlesData(
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 40,
                                  getTitlesWidget:
                                      (val, meta) => Text(
                                        "${val.toInt()}$unit",
                                        style: const TextStyle(
                                          color: Colors.grey,
                                          fontSize: 10,
                                        ),
                                      ),
                                ),
                              ),
                              bottomTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              topTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                              rightTitles: const AxisTitles(
                                sideTitles: SideTitles(showTitles: false),
                              ),
                            ),
                            borderData: FlBorderData(show: false),
                            lineBarsData: [
                              LineChartBarData(
                                spots:
                                    targetEvents.asMap().entries.map((e) {
                                      return FlSpot(
                                        e.key.toDouble(),
                                        e.value.numericValue ?? 0,
                                      );
                                    }).toList(),
                                isCurved: true,
                                gradient: LinearGradient(
                                  colors: [
                                    activeColor,
                                    activeColor.withOpacity(0.5),
                                  ],
                                ),
                                barWidth: 5,
                                isStrokeCapRound: true,
                                dotData: FlDotData(show: true),
                                belowBarData: BarAreaData(
                                  show: true,
                                  gradient: LinearGradient(
                                    colors: [
                                      activeColor.withOpacity(0.3),
                                      activeColor.withOpacity(0.0),
                                    ],
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
              ),
            ],
          ),
        );
      },
    );
  }

  String _translateType(String type) {
    if (type == 'WEIGHING') return 'PESAJE';
    if (type == 'MILK') return 'LECHE';
    if (type == 'VACCINATION') return 'VACUNA';
    return type;
  }

  Widget _infoCard(String title, List<Widget> children, Color color) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const Divider(height: 24),
            ...children,
          ],
        ),
      ),
    );
  }

  Widget _infoRow(IconData icon, String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          Icon(icon, color: Colors.grey, size: 20),
          const SizedBox(width: 15),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _infoRowWithColor(
    IconData icon,
    String label,
    String value,
    Color color,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Row(
        children: [
          FaIcon(icon, color: color, size: 20),
          const SizedBox(width: 15),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 12, color: Colors.grey),
              ),
              Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
            ],
          ),
        ],
      ),
    );
  }
}
