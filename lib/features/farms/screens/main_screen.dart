import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import '../../../services/database/app_database.dart' hide AnimalEvent;
import '../../animals/screens/animals_screen.dart';
import '../repositories/farm_repository.dart';
import '../../animals/repositories/animal_repository.dart';
import '../../../services/api_client.dart';
import '../../animals/models/animal_event.dart';
import '../../animals/screens/scanner_screen.dart';
import '../../animals/screens/animal_detail_screen.dart';
import '../../animals/screens/create_animal_screen.dart';

import 'package:provider/provider.dart';
import '../../auth/providers/auth_provider.dart';

class MainScreen extends StatefulWidget {
  final Farm farm;

  const MainScreen({super.key, required this.farm});

  @override
  State<MainScreen> createState() => _MainScreenState();
}

class _MainScreenState extends State<MainScreen> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  int _selectedIndex = 0;

  late Farm _currentFarm;
  final FarmRepository _farmRepo = FarmRepository();
  final AnimalRepository _animalRepo = AnimalRepository();
  final ApiClient _apiClient = ApiClient();

  bool _isLoadingStats = true;
  int _totalAnimals = 0;
  int _totalMales = 0;
  int _totalFemales = 0;
  double _avgWeight = 0.0;
  double _dailyMilk = 0.0;

  // 🚀 NUEVO: Guardamos los últimos eventos y un diccionario de nombres
  List<AnimalEvent> _recentEvents = [];
  Map<String, String> _animalDictionary = {};

  @override
  void initState() {
    super.initState();
    _currentFarm = widget.farm;
    _loadRealDashboardStats();
    // Apagamos el auto-sync por ahora para no bloquear la app al iniciar
    // _autoSyncInBackground();
  }

  // 🚀 MOTOR DE ESTADÍSTICAS (100% OFFLINE PARA MÁXIMA VELOCIDAD)
  Future<void> _loadRealDashboardStats() async {
    setState(() => _isLoadingStats = true);

    try {
      // 1. Traemos todo de la memoria local (¡Ultra rápido!)
      final animals = await _animalRepo.getAnimalsLocal(_currentFarm.id);
      final now = DateTime.now();

      int males = 0;
      int females = 0;
      double sumWeight = 0;
      int countWeight = 0;
      double totalMilkToday = 0.0;

      List<AnimalEvent> allLocalEvents = [];
      Map<String, String> tempDict = {};

      for (var a in animals) {
        // Llenamos el diccionario para saber cómo se llama la vaca del evento
        tempDict[a.id] = a.code;

        if (a.gender == 'MALE') males++;
        if (a.gender == 'FEMALE') females++;

        if (a.currentWeight != null && a.currentWeight! > 0) {
          sumWeight += a.currentWeight!;
          countWeight++;
        }

        // Leemos eventos SOLO locales
        final localEvents = await _animalRepo.getEvents(a.id);
        allLocalEvents.addAll(localEvents);

        // Sumar leche de hoy
        for (var e in localEvents) {
          if (e.type == 'MILK' &&
              e.eventDate.year == now.year &&
              e.eventDate.month == now.month &&
              e.eventDate.day == now.day) {
            totalMilkToday += (e.numericValue ?? 0.0);
          }
        }
      }

      // Ordenamos todos los eventos por fecha (los más nuevos primero)
      allLocalEvents.sort((a, b) => b.eventDate.compareTo(a.eventDate));

      // Tomamos solo los últimos 5 para no saturar la pantalla
      final recent = allLocalEvents.take(5).toList();

      if (mounted) {
        setState(() {
          _totalAnimals = animals.length;
          _totalMales = males;
          _totalFemales = females;
          _avgWeight = countWeight > 0 ? (sumWeight / countWeight) : 0.0;
          _dailyMilk = totalMilkToday;
          _recentEvents = recent;
          _animalDictionary = tempDict;
          _isLoadingStats = false;
        });
      }
    } catch (e) {
      print("Error cargando stats: $e");
      if (mounted) setState(() => _isLoadingStats = false);
    }
  }

  void _onItemTapped(int index) {
    setState(() {
      _selectedIndex = index;
    });
    if (index == 0) {
      _loadRealDashboardStats();
    }
  }

  Widget _getPage(int index) {
    switch (index) {
      case 0:
        return _buildDashboard();
      case 1:
        return AnimalsScreen(
          key: ValueKey(_currentFarm.id),
          farm: _currentFarm,
        );
      case 2:
        return _buildAlertsTab(); // 🚀 LLAMAMOS A LA NUEVA PANTALLA DE ALERTAS
      case 3:
        return _buildProfileTab(
          context,
        ); // 🚀 LLAMAMOS A LA NUEVA PANTALLA DE PERFIL
      default:
        return _buildDashboard();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Colors.grey[100],
      drawer: _buildDrawer(),
      body: _getPage(_selectedIndex),

      floatingActionButton: FloatingActionButton(
        heroTag: 'scanner_fab',
        backgroundColor: Colors.green[700],
        elevation: 4,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
        onPressed: () async {
          final String? scannedCode = await Navigator.push(
            context,
            MaterialPageRoute(builder: (context) => const ScannerScreen()),
          );

          if (scannedCode != null && mounted) {
            showDialog(
              context: context,
              barrierDismissible: false,
              builder:
                  (context) => const Center(
                    child: CircularProgressIndicator(color: Colors.green),
                  ),
            );

            final animals = await _animalRepo.getAnimalsLocal(_currentFarm.id);
            final match =
                animals.where((a) => a.code == scannedCode).firstOrNull;

            if (mounted) Navigator.pop(context);

            if (match != null) {
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('✅ Vaca encontrada: ${match.code}'),
                    backgroundColor: Colors.green,
                  ),
                );
                // 🚀 TRUCO: Esperamos a que vuelva del perfil para recargar el dashboard
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (context) => AnimalDetailScreen(animal: match),
                  ),
                );
                _loadRealDashboardStats(); // Recargamos la leche y pesos nuevos!
              }
            } else {
              if (mounted) {
                showDialog(
                  context: context,
                  builder:
                      (context) => AlertDialog(
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        title: const Row(
                          children: [
                            Icon(
                              Icons.new_releases,
                              color: Colors.orange,
                              size: 30,
                            ),
                            SizedBox(width: 10),
                            Text("Arete Nuevo"),
                          ],
                        ),
                        content: Text(
                          "El código escaneado ($scannedCode) no pertenece a ningún animal.\n\n¿Quieres crear una vaca nueva con este arete?",
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text(
                              "Cancelar",
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.green[700],
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                            onPressed: () async {
                              Navigator.pop(context);
                              await Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder:
                                      (context) => CreateAnimalScreen(
                                        farmId: _currentFarm.id,
                                        initialCode: scannedCode,
                                      ),
                                ),
                              );
                              _loadRealDashboardStats(); // Recargamos al crear vaca nueva
                            },
                            child: const Text(
                              "Crear Vaca",
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ),
                );
              }
            }
          }
        },
        child: const Icon(Icons.qr_code_scanner, color: Colors.white, size: 28),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,

      bottomNavigationBar: BottomAppBar(
        shape: const CircularNotchedRectangle(),
        notchMargin: 8.0,
        color: Colors.white,
        elevation: 10,
        child: SizedBox(
          height: 60,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildNavItem(
                    Icons.dashboard_outlined,
                    Icons.dashboard,
                    'Finca',
                    0,
                  ),
                  _buildNavItem(
                    FontAwesomeIcons.cow,
                    FontAwesomeIcons.cow,
                    'Animales',
                    1,
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildNavItem(
                    Icons.notifications_none,
                    Icons.notifications,
                    'Alertas',
                    2,
                  ),
                  _buildNavItem(
                    Icons.person_outline,
                    Icons.person,
                    'Perfil',
                    3,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavItem(
    IconData outlineIcon,
    IconData solidIcon,
    String label,
    int index,
  ) {
    final isSelected = _selectedIndex == index;
    final color = isSelected ? Colors.green[700]! : Colors.grey;
    final icon = isSelected ? solidIcon : outlineIcon;

    return MaterialButton(
      minWidth: 80,
      onPressed: () => _onItemTapped(index),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: isSelected ? 26 : 24),
          const SizedBox(height: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 10,
              fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer() {
    return Drawer(
      child: Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.only(
              top: 50,
              bottom: 20,
              left: 20,
              right: 20,
            ),
            decoration: BoxDecoration(color: Colors.green[800]),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const CircleAvatar(
                  radius: 30,
                  backgroundColor: Colors.white,
                  child: Icon(Icons.person, size: 35, color: Colors.green),
                ),
                const SizedBox(height: 15),
                const Text(
                  "Administrador",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                Text(
                  _currentFarm.name,
                  style: const TextStyle(color: Colors.white70, fontSize: 14),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.all(15),
            alignment: Alignment.centerLeft,
            child: const Text(
              "CAMBIAR DE FINCA",
              style: TextStyle(
                color: Colors.grey,
                fontWeight: FontWeight.bold,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: FutureBuilder<List<Farm>>(
              future: _farmRepo.getFarms(),
              builder: (context, snapshot) {
                if (!snapshot.hasData)
                  return const Center(child: CircularProgressIndicator());
                final farms = snapshot.data!;
                return ListView.builder(
                  padding: EdgeInsets.zero,
                  itemCount: farms.length,
                  itemBuilder: (context, index) {
                    final f = farms[index];
                    final isSelected = f.id == _currentFarm.id;
                    return ListTile(
                      leading: Icon(
                        Icons.landscape,
                        color: isSelected ? Colors.green : Colors.grey,
                      ),
                      title: Text(
                        f.name,
                        style: TextStyle(
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                      ),
                      trailing:
                          isSelected
                              ? const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                              )
                              : null,
                      selected: isSelected,
                      selectedTileColor: Colors.green.withOpacity(0.1),
                      onTap: () {
                        setState(() {
                          _currentFarm = f;
                          _loadRealDashboardStats();
                        });
                        Navigator.pop(context);
                      },
                    );
                  },
                );
              },
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text(
              "Cerrar Sesión",
              style: TextStyle(color: Colors.red),
            ),
            onTap: () {
              // 1. Cerramos el menú lateral deslizable
              Navigator.pop(context);

              // 2. Le damos la orden al cerebro de la app para que borre la sesión
              Provider.of<AuthProvider>(context, listen: false).logout();
            },
          ),
          const SizedBox(height: 20),
        ],
      ),
    );
  }

  Widget _buildDashboard() {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        backgroundColor: Colors.green[700],
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.menu, color: Colors.white),
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              _currentFarm.name,
              style: const TextStyle(
                fontWeight: FontWeight.bold,
                color: Colors.white,
                fontSize: 18,
              ),
            ),
            const Text(
              "Resumen de Productividad",
              style: TextStyle(fontSize: 12, color: Colors.white70),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.cloud_upload, color: Colors.white),
            tooltip: "Respaldar datos en la nube",
            onPressed: () async {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('☁️ Subiendo registros a la nube...'),
                ),
              );
              try {
                await _animalRepo.uploadLocalAnimals();
                await _animalRepo.syncEventsWithServer();
                await _animalRepo.downloadAnimalsFromWeb(_currentFarm.id);
                _loadRealDashboardStats();
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('✅ Sincronización completa'),
                      backgroundColor: Colors.green,
                    ),
                  );
                }
              } catch (e) {
                if (mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('Error al subir: $e'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
          ),
        ],
      ),
      body:
          _isLoadingStats
              ? const Center(
                child: CircularProgressIndicator(color: Colors.green),
              )
              : ListView(
                padding: const EdgeInsets.all(16.0),
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.orange[400]!, Colors.deepOrange],
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.star, color: Colors.white, size: 30),
                        const SizedBox(width: 15),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                "Pásate a PRO",
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 16,
                                ),
                              ),
                              Text(
                                "Agrega animales ilimitados y reportes",
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: Colors.orange,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(20),
                            ),
                          ),
                          onPressed: () {},
                          child: const Text(
                            "VER PLANES",
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  const Text(
                    "INVENTARIO",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: const [
                        BoxShadow(
                          color: Colors.black12,
                          blurRadius: 4,
                          offset: Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMiniStat(
                          "Total",
                          _totalAnimals.toString(),
                          FontAwesomeIcons.cow,
                          Colors.green,
                        ),
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.grey[300],
                        ),
                        _buildMiniStat(
                          "Machos",
                          _totalMales.toString(),
                          FontAwesomeIcons.mars,
                          Colors.blue,
                        ),
                        Container(
                          width: 1,
                          height: 40,
                          color: Colors.grey[300],
                        ),
                        _buildMiniStat(
                          "Hembras",
                          _totalFemales.toString(),
                          FontAwesomeIcons.venus,
                          Colors.pink,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 25),
                  const Text(
                    "PRODUCCIÓN",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: _buildMetricCard(
                          title: "Prom. Peso",
                          value: "${_avgWeight.toStringAsFixed(1)} Kg",
                          icon: Icons.monitor_weight,
                          color: Colors.redAccent,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildMetricCard(
                          title: "Leche (Hoy)",
                          value: "${_dailyMilk.toStringAsFixed(1)} L",
                          icon: Icons.water_drop,
                          color: Colors.lightBlue,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 25),

                  // 🚀 NUEVA SECCIÓN: ÚLTIMOS REGISTROS
                  const Text(
                    "ÚLTIMOS REGISTROS",
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: Colors.grey,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 10),
                  if (_recentEvents.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(20),
                      alignment: Alignment.center,
                      child: const Text(
                        "Aún no hay actividades registradas.",
                        style: TextStyle(color: Colors.grey),
                      ),
                    )
                  else
                    ..._recentEvents
                        .map((e) => _buildRecentEventTile(e))
                        .toList(),

                  const SizedBox(
                    height: 80,
                  ), // Padding extra para que el botón flotante no tape la lista
                ],
              ),
    );
  }

  // 🚀 WIDGET PARA DIBUJAR CADA EVENTO RECIENTE
  Widget _buildRecentEventTile(AnimalEvent event) {
    // Buscamos el código de la vaca usando el diccionario que llenamos arriba
    final cowCode = _animalDictionary[event.animalId] ?? 'Desconocida';
    final isMilk = event.type == 'MILK';
    final icon = isMilk ? Icons.water_drop : Icons.monitor_weight;
    final color = isMilk ? Colors.blue : Colors.pink;
    final unit = isMilk ? 'L' : 'Kg';
    final title = isMilk ? 'Ordeño' : 'Pesaje';

    // Formato de fecha rápido (DD/MM)
    final dateStr =
        "${event.eventDate.day.toString().padLeft(2, '0')}/${event.eventDate.month.toString().padLeft(2, '0')}";

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 2, offset: Offset(0, 1)),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: color.withOpacity(0.1),
            child: Icon(icon, color: color, size: 20),
          ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  "$title - Vaca $cowCode",
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  dateStr,
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
              ],
            ),
          ),
          Text(
            "${event.numericValue} $unit",
            style: TextStyle(
              fontWeight: FontWeight.bold,
              color: color,
              fontSize: 16,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricCard({
    required String title,
    required String value,
    required IconData icon,
    required Color color,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(color: Colors.black12, blurRadius: 4, offset: Offset(0, 2)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(8),
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              shape: BoxShape.circle,
            ),
            child: FaIcon(icon, color: color, size: 20),
          ),
          const SizedBox(height: 12),
          Text(
            value,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
          Text(title, style: TextStyle(color: Colors.grey[600], fontSize: 12)),
        ],
      ),
    );
  }

  Widget _buildMiniStat(
    String label,
    String value,
    IconData icon,
    Color color,
  ) {
    return Column(
      children: [
        FaIcon(icon, color: color, size: 24),
        const SizedBox(height: 8),
        Text(
          value,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        Text(label, style: const TextStyle(fontSize: 12, color: Colors.grey)),
      ],
    );
  }

  // =========================================================
  // 🚀 PANTALLA DE ALERTAS (ESTADO VACÍO ELEGANTE)
  // =========================================================
  Widget _buildAlertsTab() {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.green[700],
        elevation: 0,
        title: const Text(
          'Centro de Alertas',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(30),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle_outline,
                size: 100,
                color: Colors.green[500],
              ),
            ),
            const SizedBox(height: 30),
            const Text(
              "¡Todo bajo control!",
              style: TextStyle(
                fontSize: 24,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            const SizedBox(height: 15),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 40),
              child: Text(
                "No tienes alertas sanitarias, partos próximos, ni tareas pendientes en este momento.",
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 14, height: 1.5),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // =========================================================
  // 🚀 PANTALLA DE PERFIL (CONECTADA AL AUTH PROVIDER)
  // =========================================================
  Widget _buildProfileTab(BuildContext context) {
    // Leemos los datos del proveedor que hicimos en la Fase 3
    final authProvider = Provider.of<AuthProvider>(context);
    final farm = authProvider.currentFarm;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        backgroundColor: Colors.green[700],
        elevation: 0,
        title: const Text(
          'Mi Perfil',
          style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const SizedBox(height: 20),
            // Avatar
            Center(
              child: Stack(
                children: [
                  Container(
                    width: 120,
                    height: 120,
                    decoration: BoxDecoration(
                      color: Colors.green[100],
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 4),
                      boxShadow: const [
                        BoxShadow(color: Colors.black12, blurRadius: 10),
                      ],
                    ),
                    child: Icon(
                      Icons.person,
                      size: 60,
                      color: Colors.green[800],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Textos del usuario
            const Text(
              "Administrador Principal",
              style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 5),
            Text(
              farm?.name ?? "Sin finca asignada",
              style: TextStyle(
                fontSize: 16,
                color: Colors.green[700],
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 40),

            // Tarjeta de Opciones
            Card(
              elevation: 2,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(15),
              ),
              child: Column(
                children: [
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.edit, color: Colors.blue[700]),
                    ),
                    title: const Text(
                      "Editar Datos Personales",
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: Colors.grey,
                    ),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            "Opciones de edición en la próxima actualización.",
                          ),
                        ),
                      );
                    },
                  ),
                  const Divider(height: 1, indent: 60),
                  ListTile(
                    leading: Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: Colors.orange[50],
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(
                        Icons.help_outline,
                        color: Colors.orange[700],
                      ),
                    ),
                    title: const Text(
                      "Soporte Técnico",
                      style: TextStyle(fontWeight: FontWeight.w500),
                    ),
                    trailing: const Icon(
                      Icons.arrow_forward_ios,
                      size: 16,
                      color: Colors.grey,
                    ),
                    onTap: () {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text("Contactando a soporte..."),
                        ),
                      );
                    },
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // 🚀 BOTÓN DE CERRAR SESIÓN ROJO
            SizedBox(
              width: double.infinity,
              height: 55,
              child: ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red[50],
                  foregroundColor: Colors.red[700],
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(15),
                    side: BorderSide(color: Colors.red[200]!, width: 1),
                  ),
                ),
                icon: const Icon(Icons.logout),
                label: const Text(
                  "CERRAR SESIÓN",
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                onPressed: () {
                  // Reutilizamos la función mágica que creaste
                  authProvider.logout();
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
